# 从指针文件读 SIDE 路径并 source 目标脚本（避开 Hashimoto's 进 -e 单引号）
# 用法: Rscript _run_r_with_side_env.R <target.R>
args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) stop("need target R script")
target <- args[[1L]]
ptr_cands <- c(
  Sys.getenv("HASHIMOTO_SIDE_CKPT_FILE", unset = ""),
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt"
)
ptr_cands <- ptr_cands[nzchar(ptr_cands)]
ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
for (p in ptr_cands) {
  if (!file.exists(p)) next
  lines <- trimws(readLines(p, warn = FALSE))
  lines <- lines[nzchar(lines)]
  if (!length(lines)) next
  if (!nzchar(ck)) ck <- lines[[1L]]
  if (!nzchar(rs) && length(lines) >= 2L) rs <- lines[[2L]]
  break
}
if (!nzchar(ck)) stop("no SIDE ckpt (ptr or env)")
Sys.setenv(
  MEDICAL_BLOCKS_ROOT = "E:/01block/01Block-new-Final",
  HASHIMOTO_SIDE_CKPT = ck,
  HASHIMOTO_SIDE_RS = if (nzchar(rs)) rs else "",
  HASHIMOTO_BKMR_ITER = Sys.getenv("HASHIMOTO_BKMR_ITER", "10000"),
  HASHIMOTO_BKMR_VARSEL = Sys.getenv("HASHIMOTO_BKMR_VARSEL", "TRUE"),
  HASHIMOTO_SKIP_STRATUM_BKMR = Sys.getenv("HASHIMOTO_SKIP_STRATUM_BKMR", "1")
)
source(target, local = FALSE)
