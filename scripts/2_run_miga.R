################################################################################
# Run MiGA via Docker (persistent container setup)
################################################################################

# ------------------------------------------------------------------------------
# Configuration
# https://miga.gitbook.io/main-1/10WEtzu06EHwzW762VwX/miga-docker/
# installing-docker/creating-the-container/using-docker-commands
# ------------------------------------------------------------------------------
host_miga_dir    <- "/Users/mkohn/dev/ancient_symbionts"
container_name   <- "miga-web"
container_data   <- "/home/ubuntu/miga-data"

# Project dir will live inside the mounted data directory
project_dir      <- "miga_project_06_04"
path_to_fna      <- "data/downloaded_genomes/ncbi_dataset/data"

# ------------------------------------------------------------------------------
# Docker helper
# Runs a miga command inside the existing persistent container.
# Uses the miga-data directory as working directory.
# ------------------------------------------------------------------------------
docker_miga <- function(...) {
  args <- paste(...)
  cmd  <- paste0(
    "docker exec -w ", container_data, " ",
    container_name, " ",
    "miga ", args
  )
  message("Running: ", cmd)
  system(cmd)
}

# ------------------------------------------------------------------------------
# Make sure the container is running
# ------------------------------------------------------------------------------
message("Starting miga-web container...")
system("docker start miga-web")
Sys.sleep(3)  # give it a moment to come up

# ------------------------------------------------------------------------------
# Initialize a MiGA project
# ------------------------------------------------------------------------------
message("Initializing MiGA project...")
docker_miga("new -P", project_dir, "-t genomes")

# ------------------------------------------------------------------------------
# Add .fna files to the project
# ------------------------------------------------------------------------------
message("Adding .fna files to MiGA project...")

fna_files <- list.files(
  path      = file.path(host_miga_dir, path_to_fna),
  pattern   = "\\.fna$",
  full.names = FALSE,
  recursive  = TRUE
)

for (file in fna_files) {
  dataset_name <- gsub("\\.", "_", basename(dirname(file)))
  # Path inside the container
  container_file <- file.path(container_data, path_to_fna, file)
  docker_miga("add -P", project_dir,
              "-D", dataset_name,
              "-t genome",
              "-i assembly",
              container_file)
}
message("Added .fna files to project.")

# ------------------------------------------------------------------------------
# Verify datasets were added
# ------------------------------------------------------------------------------
message("Verifying datasets...")
docker_miga("ls -P", project_dir)

# ------------------------------------------------------------------------------
# Start processing
# ------------------------------------------------------------------------------
message("Starting MiGA daemon...")
system(paste0(
  "docker exec -d -w ", container_data, " ",
  container_name, " ",
  "miga daemon start -P ", project_dir
))

# ------------------------------------------------------------------------------
# Check on it
# ------------------------------------------------------------------------------
message("Checking status...")
system(paste("docker exec -w",
             container_data,
             "miga-web miga ls -P",
             project_dir,
             "-t"))

# ------------------------------------------------------------------------------
# Stop processing
# ------------------------------------------------------------------------------
message("Stopping MiGA daemon...")
docker_miga("daemon stop -P", project_dir)

# Stop the container when done
system("docker stop miga-web")
