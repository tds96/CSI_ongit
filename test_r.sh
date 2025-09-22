#!/bin/bash
#SBATCH --job-name=test_array
#SBATCH --output=/scratch/td2248/CSI/logs/test_array_%A_%a.out
#SBATCH --error=/scratch/td2248/CSI/logs/test_array_%A_%a.err
#SBATCH --partition=short
#SBATCH --time=00:05:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --array=2004-2006%2   # 3 jobs, 2 at a time

module purge
module load r/gcc/4.3.3

Rscript --vanilla -e "cat('Year:', ${SLURM_ARRAY_TASK_ID}, 'R version:', R.version.string, '\n')"
