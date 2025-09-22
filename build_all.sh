#!/bin/bash
#SBATCH --job-name=nielsen_build
#SBATCH --output=/scratch/td2248/CSI/logs/build_all_%j.out
#SBATCH --error=/scratch/td2248/CSI/logs/build_all_%j.err
#SBATCH --partition=short
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G

# ============================================================
# MASTER JOB: build panel, launch HHM array, then stack
# ============================================================

module purge
module load r/gcc/4.3.3

mkdir -p /scratch/td2248/CSI/logs

echo ">>> Step 1: Build panel_year with income_current + medians"
srun -n 1 Rscript --vanilla /home/td2248/CSI/CSI_ongit/01_build_panel_year.R

echo ">>> Step 2: Submit HHM array (per year)"
array_jobid=$(sbatch --parsable <<'EOF'
#!/bin/bash
#SBATCH --job-name=hhm_array
#SBATCH --output=/scratch/td2248/CSI/logs/hhm_%A_%a.out
#SBATCH --error=/scratch/td2248/CSI/logs/hhm_%A_%a.err
#SBATCH --partition=short
#SBATCH --time=03:00:00
#SBATCH --cpus-per-task=6
#SBATCH --mem=32G
#SBATCH --array=2004-2016%8   # Run max 8 years at a time

module purge
module load r/gcc/4.3.3
Rscript --vanilla /home/td2248/CSI/CSI_ongit/02_build_hhm_year_new.R \${SLURM_ARRAY_TASK_ID}
EOF
)

echo ">>> Step 3: Submit final stacking job (after array completes)"
sbatch --dependency=afterok:$array_jobid <<'EOF'
#!/bin/bash
#SBATCH --job-name=hhm_stack
#SBATCH --output=/scratch/td2248/CSI/logs/stack_%j.out
#SBATCH --error=/scratch/td2248/CSI/logs/stack_%j.err
#SBATCH --partition=short
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G

module purge
module load r/gcc/4.3.3
Rscript --vanilla /home/td2248/CSI/CSI_ongit/03_stack_finalize.R
EOF
