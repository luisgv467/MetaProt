# MetaProt

![Snakemake](https://img.shields.io/badge/Snakemake-7.3.7-brightgreen) ![Bakta](https://img.shields.io/badge/Bakta-1.11.0-blue) ![eggNOG--mapper](https://img.shields.io/badge/eggNOG--mapper-2.1.11-blue) ![antiSMASH](https://img.shields.io/badge/antiSMASH-6.0.0-orange)

## Overview

MetaProt is a Snakemake workflow for structural and functional annotation of bacterial genomes, including isolate genomes and metagenome-assembled genomes (MAGs). It integrates Bakta for primary genome annotation, eggNOG-mapper for orthology-based functional characterisation, KofamScan for complementary KEGG Orthology (KO) assignments, and antiSMASH for biosynthetic gene cluster (BGC) prediction.

MetaProt provides genome-level annotation files suitable for downstream analyses of functional potential and biosynthetic repertoires. It does not infer gene expression or experimentally demonstrate metabolic activity. Comparative statistical analyses, KO/COG filtering and BGC parsing are not included in this workflow.

## Workflow

```mermaid
flowchart TD
    A[Genome FASTA files] --> B[Bakta]
    B -->|Predicted proteins| C[eggNOG-mapper]
    B -->|Predicted proteins| D[KofamScan - optional]
    B -->|Annotated GenBank| E[antiSMASH]
    C --> F[Genome annotation outputs]
    D --> F
    E --> F
```

| Tool | Function | Version in this release draft |
| --- | --- | --- |
| [Snakemake](https://snakemake.readthedocs.io/en/v7.3.7/) | Workflow management | 7.3.7 |
| [Bakta](https://github.com/oschwengers/bakta) | Structural and functional annotation | 1.11.0 |
| [eggNOG-mapper](https://github.com/eggnogdb/eggnog-mapper) | DIAMOND-based functional annotation, including KO and COG assignments | 2.1.11 |
| [KofamScan](https://github.com/takaram/kofam_scan) | HMM-based KO annotation | Not pinned; historical version unknown |
| [antiSMASH](https://github.com/antismash/antismash) | Bacterial BGC prediction in minimal mode | 6.0.0 |

The versions above follow the thesis Methods where specified. The supplied later eggNOG environment export instead contains eggNOG-mapper 2.1.13 and Python 3.9.23; a sanitised copy is included as `envs/eggnog.original-2.1.13.yaml` for reference. The default workflow uses 2.1.11 as reported in the Methods. Verify the version in the original `.emapper.annotations` headers before claiming exact reproduction. Python 3.10.14 is the reported workflow-level Python version, not necessarily the interpreter in each rule-specific environment. Exact historical dependency builds and annotation database snapshots have not been established.

## Requirements and installation

- Linux (a Linux x86-64 system is recommended for these historical packages).
- Conda or Miniconda, with access to conda-forge and Bioconda.
- Sufficient CPU, memory and storage for the genome collection and external databases. Database downloads are large and are not included.

Clone the repository:

```bash
git clone https://github.com/luisgv467/MetaProt.git
cd MetaProt
```

Install the workflow manager:

```bash
conda create -n metaprot -c conda-forge -c bioconda \
    --strict-channel-priority python=3.10.14 snakemake=7.3.7 'pulp<2.8'
conda activate metaprot
```

Separate rule environments are provided in `envs/`. Snakemake deploys them with `--use-conda`. The older Snakemake version is paired with a compatible PuLP constraint. These specifications are not full dependency locks and have not been solved or run as part of this release draft.

## Database preparation

Download the reference databases separately. Use the versions compatible with the software specified above; record database releases, download dates and checksums for reproducibility. Set all paths in `config/config.yml`. Do not upload database files to GitHub.

The commands below use an absolute database root shared by the workflow and setup environments:

```bash
DB_ROOT="$PWD/databases"
mkdir -p "$DB_ROOT"
```

### 1. Bakta

Bakta v1.11.0 uses database schema version 6. Use a compatible full database (or the light database if appropriate for your analysis). The database type and precise release used in the original analysis have not been confirmed.

```bash
conda env create -f envs/bakta.yaml
conda run -n metaprot-bakta bakta_db download \
    --output "$DB_ROOT/bakta" --type full
```

Set `databases.bakta` to the actual extracted database directory containing the database files (typically `databases/bakta/db`). Refer to the [Bakta v1.11.0 documentation](https://pypi.org/project/bakta/1.11.0/) and [database releases](https://github.com/oschwengers/bakta/releases) for compatibility.

### 2. eggNOG-mapper

Use eggNOG v5-series mapper databases (normally emapperdb 5.0.2 for eggNOG-mapper 2.1.x), not eggNOG v7 databases intended for mapper v3. The exact database patch version used for the thesis is unconfirmed.

```bash
mkdir -p "$DB_ROOT/eggnog-data"
conda env create -f envs/eggnog.yaml
conda run -n metaprot-eggnog download_eggnog_data.py \
    -y --data_dir "$DB_ROOT/eggnog-data"
```

Older download scripts may use obsolete hostnames and return HTTP 404. If this occurs, consult the [upstream v2 download issue](https://github.com/eggnogdb/eggnog-mapper/issues/587) for the updated download host and obtain the same compatible database version; do not switch to v7. Check that `eggnog.db`, `eggnog.taxa.db` (and companion files as required), and `eggnog_proteins.dmnd` are installed. See the [eggNOG-mapper releases](https://github.com/eggnogdb/eggnog-mapper/releases).

Set `databases.eggnog` to the resulting directory. The workflow uses protein input from Bakta and DIAMOND mode.

### 3. KofamScan (optional)

If `run_kofam: true`, obtain the KOfam profile HMM collection and corresponding `ko_list` from the [official KOfam download directory](https://www.genome.jp/ftp/db/kofam/). Use matching snapshots of these files. Respect KEGG database access and redistribution terms.

```bash
mkdir -p "$DB_ROOT/kofam"
cd "$DB_ROOT/kofam"
wget https://www.genome.jp/ftp/db/kofam/profiles.tar.gz
wget https://www.genome.jp/ftp/db/kofam/ko_list.gz
tar -xzf profiles.tar.gz
gunzip ko_list.gz
cd -
```

Set `databases.kofam_profiles` to the extracted `profiles/` directory and `databases.kofam_ko_list` to the `ko_list` file. See [KofamScan documentation](https://github.com/takaram/kofam_scan). The current download is not necessarily the historical database used by the original workflow. The KEGG release 118 cited for downstream pathway mapping in the thesis is a separate resource, not an established KOfam database snapshot.

### 4. antiSMASH

Use the database downloader from the antiSMASH 6.0.0 environment, not a newer major version. See the [installation documentation](https://docs.antismash.secondarymetabolites.org/install/) and [v6.0.0 source](https://github.com/antismash/antismash/tree/6-0-0).

```bash
mkdir -p "$DB_ROOT/antismash"
conda env create -f envs/antismash.yaml
conda run -n metaprot-antismash download-antismash-databases \
    --database-dir "$DB_ROOT/antismash"
conda run -n metaprot-antismash antismash \
    --databases "$DB_ROOT/antismash" --check-prereqs
```

Set `databases.antismash` to the database root. The historical version may require older dependencies or access to archived database files; follow upstream instructions if environment solving or downloading fails. Exact historical antiSMASH database versions have not been confirmed.

## Input data

MetaProt expects a flat directory of nucleotide FASTA files, one per bacterial genome. Files must use the `.fasta` extension. No paired-end reads or assemblies organised in individual sample folders are required.

```text
genomes/
├── genome_001.fasta
└── genome_002.fasta
```

Create a plain-text sample list containing genome identifiers without the `.fasta` extension, one per line. Do not include a header or paths.

```text
genome_001
genome_002
```

Copy the example list and edit it, or generate it directly from your genome directory:

```bash
cp samples.example.txt samples.txt
# Alternatively:
for file in genomes/*.fasta; do
    [ -f "$file" ] || continue
    basename "$file" .fasta
done > samples.txt
```

Identifiers must be unique and can contain letters, numbers, underscores, periods and hyphens; start with a letter, number or underscore. Do not use whitespace within an identifier.

## Configuration

Copy the distributed configuration to an ignored local file to avoid committing private paths:

```bash
cp config/config.yml config/config.local.yml
```

Edit `config/config.local.yml`:

```yaml
input_path: "genomes"
samples: "samples.txt"
output: "output"
run_kofam: true

databases:
  bakta: "/path/to/bakta/db"
  eggnog: "/path/to/eggnog-data"
  kofam_profiles: "/path/to/kofam/profiles"
  kofam_ko_list: "/path/to/kofam/ko_list"
  antismash: "/path/to/antismash-databases"

threads:
  bakta: 4
  eggnog: 8
  kofam: 8
  antismash: 8
```

| Parameter | Description |
| --- | --- |
| `input_path` | Directory of `.fasta` files |
| `samples` | Genome identifier list |
| `output` | Parent directory for `Results/` |
| `run_kofam` | Whether to include KofamScan; set to `false` to run only Bakta, eggNOG-mapper and antiSMASH |
| `databases` | Paths to the external annotation databases |
| `threads` | Requested CPU threads per rule |

Relative paths are interpreted from the working directory. Run the workflow from the repository root. The original `input` configuration entry was unused by the Snakefile; it is replaced by the explicit `samples` field.

## Running MetaProt

### Local execution

```bash
conda activate metaprot
snakemake --configfile config/config.local.yml --use-conda \
    --conda-frontend conda --cores 16 -k \
    --rerun-incomplete --latency-wait 60
```

Adjust `--cores` to available CPUs and adjust per-rule threads in your local configuration. Limit concurrency to fit available memory.

### HPC execution

```bash
snakemake --configfile config/config.local.yml --use-conda \
    --conda-frontend conda --profile /path/to/cluster_profile \
    -k -j 200 --rerun-incomplete --latency-wait 120 --scheduler greedy
```

Provide a profile appropriate to your HPC scheduler (e.g. Slurm or LSF), with memory, wall-time and CPU settings appropriate to each annotation task. No institution-specific profile is distributed. See [Snakemake v7.3.7 documentation](https://snakemake.readthedocs.io/en/v7.3.7/executing/cli.html). Add `-n` to either command for an optional dry run.

## Output

MetaProt creates a `Results/` directory within the configured output path. Outputs are organised by genome:

```text
output/Results/
├── Bakta/genome_001/
│   ├── genome_001.faa
│   ├── genome_001.gbff
│   └── ...
├── eggNOG/genome_001/
│   ├── genome_001.emapper.annotations
│   └── ...
├── Kofam/genome_001/
│   └── genome_001.tsv
├── Antismash/genome_001/
│   └── ...
├── logs/
└── flags/
    └── genome_001_done.txt
```

| Output | Description |
| --- | --- |
| `Bakta/` | Predicted proteins (`.faa`), annotated GenBank records (`.gbff`), and additional structural and functional annotations |
| `eggNOG/` | Orthology-based annotation tables containing COG categories, KEGG KO identifiers and additional functional assignments |
| `Kofam/` | Optional KOfam annotation output; `.tsv` is the historical filename extension, while content follows the default KofamScan output format |
| `Antismash/` | BGC predictions and annotation files, including GenBank and JSON outputs as generated by antiSMASH |
| `logs/` | Per-genome, per-tool execution logs |
| `flags/` | Completion indicators for successfully completed rules |

The pipeline preserves antiSMASH's original `--minimal`, `--taxon bacteria` and `--genefinding-tool prodigal` options. Unlike the original script, generated HTML assets are retained if produced. A genome without predicted BGCs is not necessarily a failed annotation.

## Reproducibility and scope

This release draft is a portable adaptation of the original workflow. The following changes do not represent a claim of identical analytical results:

- Database paths and the sample list are configurable, and private paths have been removed.
- Individual Conda environments and per-rule logs are provided; the primary software versions follow the thesis, with the supplied later eggNOG environment preserved separately for reference.
- KofamScan remains enabled by default but can be disabled. KofamScan failures now stop that job rather than being ignored; temporary directories are unique to each genome.
- Key eggNOG and Kofam outputs are declared explicitly, and antiSMASH's output directory is tracked. Existing generated outputs may be replaced when a rule reruns; use a fresh output directory when comparing workflows.
- Downstream R analyses (e.g. bacterial eggNOG filtering, E-value thresholding, KO pathway restriction using KEGG release 118, COG profiling and antiSMASH protocluster extraction) are separate from MetaProt and are not automatically performed here.

The portable workflow has not undergone independent end-to-end validation or Conda environment resolution. Retain the historical workflow, software environments and database versions for exact reproduction of published results.

## Author and citation

Luis Antonio González Villaseca.

If using MetaProt in research, cite the versioned repository release, specify the software and database versions used, and cite the individual annotation tools and databases. See the citations in the upstream documentation linked above.

## Licence and contact

See the repository's `LICENSE` file once an appropriate licence has been agreed and added. Third-party software and databases remain subject to their respective licences and usage terms.

For questions, suggestions or bug reports, open an issue at <https://github.com/luisgv467/MetaProt/issues>.
