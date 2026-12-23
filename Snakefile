"""MetaProt: structural and functional annotation of bacterial genomes."""
import os
import re

configfile: "config/config.yml"

INPUT_PATH = config["input_path"]
OUTPUT = os.path.join(config["output"], "Results")
DB = config["databases"]
THREADS = config["threads"]
RUN_KOFAM = config.get("run_kofam", True)
with open(config["samples"]) as handle:
    GENOMES = handle.read().split()
if not GENOMES or len(set(GENOMES)) != len(GENOMES):
    raise ValueError("Sample list must contain unique genome identifiers and must not be empty.")
if any(not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", g) for g in GENOMES):
    raise ValueError("Use genome identifiers containing letters, numbers, underscores, dots or hyphens, starting with a letter, number or underscore.")

BAKTA = os.path.join(OUTPUT, "Bakta", "{genome}")
EGGNOG = os.path.join(OUTPUT, "eggNOG", "{genome}")
KOFAM = os.path.join(OUTPUT, "Kofam", "{genome}")
ANTISMASH = os.path.join(OUTPUT, "Antismash", "{genome}")
FLAGS = os.path.join(OUTPUT, "flags")
LOGS = os.path.join(OUTPUT, "logs")

rule all:
    input:
        expand(os.path.join(FLAGS, "{genome}_done.txt"), genome=GENOMES)

rule bakta:
    input:
        genome=os.path.join(INPUT_PATH, "{genome}.fasta")
    output:
        faa=os.path.join(BAKTA, "{genome}.faa"),
        gbk=os.path.join(BAKTA, "{genome}.gbff"),
        flag=os.path.join(FLAGS, "{genome}_bakta_done.txt")
    params:
        outdir=BAKTA,
        db=DB["bakta"]
    threads: THREADS["bakta"]
    conda: "envs/bakta.yaml"
    log: os.path.join(LOGS, "{genome}.bakta.log")
    shell:
        """
        bakta --threads {threads} --db {params.db:q} --output {params.outdir:q} \
            --prefix {wildcards.genome:q} --force {input.genome:q} > {log:q} 2>&1
        touch {output.flag:q}
        """

rule eggnog:
    input:
        faa=rules.bakta.output.faa,
        flag=rules.bakta.output.flag
    output:
        annotations=os.path.join(EGGNOG, "{genome}.emapper.annotations"),
        flag=os.path.join(FLAGS, "{genome}_eggnog_done.txt")
    params:
        outdir=EGGNOG,
        db=DB["eggnog"]
    threads: THREADS["eggnog"]
    conda: "envs/eggnog.yaml"
    log: os.path.join(LOGS, "{genome}.eggnog.log")
    shell:
        """
        mkdir -p {params.outdir:q}
        emapper.py -i {input.faa:q} -o {wildcards.genome:q} -m diamond \
            --cpu {threads} --data_dir {params.db:q} --output_dir {params.outdir:q} \
            --override > {log:q} 2>&1
        touch {output.flag:q}
        """

rule kofam:
    input:
        faa=rules.bakta.output.faa,
        flag=rules.bakta.output.flag
    output:
        annotations=os.path.join(KOFAM, "{genome}.tsv"),
        flag=os.path.join(FLAGS, "{genome}_kofam_done.txt")
    params:
        outdir=KOFAM,
        tmpdir=os.path.join(KOFAM, "tmp"),
        profiles=DB.get("kofam_profiles", ""),
        ko_list=DB.get("kofam_ko_list", "")
    threads: THREADS["kofam"]
    conda: "envs/kofam.yaml"
    log: os.path.join(LOGS, "{genome}.kofam.log")
    shell:
        """
        mkdir -p {params.outdir:q}
        exec_annotation --cpu {threads} --profile {params.profiles:q} \
            --ko-list {params.ko_list:q} --tmp-dir {params.tmpdir:q} \
            -o {output.annotations:q} {input.faa:q} > {log:q} 2>&1
        touch {output.flag:q}
        """

rule antismash:
    input:
        gbk=rules.bakta.output.gbk,
        flag=rules.bakta.output.flag
    output:
        outdir=directory(ANTISMASH),
        flag=os.path.join(FLAGS, "{genome}_antismash_done.txt")
    params:
        db=DB["antismash"]
    threads: THREADS["antismash"]
    conda: "envs/antismash.yaml"
    log: os.path.join(LOGS, "{genome}.antismash.log")
    shell:
        """
        antismash --genefinding-tool prodigal --taxon bacteria --minimal \
            --cpus {threads} --databases {params.db:q} --output-dir {output.outdir:q} \
            {input.gbk:q} > {log:q} 2>&1
        touch {output.flag:q}
        """

rule end:
    input:
        bakta_faa=rules.bakta.output.faa,
        bakta_gbk=rules.bakta.output.gbk,
        eggnog=rules.eggnog.output.annotations,
        eggnog_flag=rules.eggnog.output.flag,
        antismash=rules.antismash.output.outdir,
        antismash_flag=rules.antismash.output.flag,
        kofam=[rules.kofam.output.annotations, rules.kofam.output.flag] if RUN_KOFAM else []
    output:
        flag=os.path.join(FLAGS, "{genome}_done.txt")
    shell:
        "touch {output.flag:q}"
