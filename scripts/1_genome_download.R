################################################################################
# Download genomes using CSV file (provided by Dr. Boyd)
# This is only requuired for getting accession numbers based on the assembly IDs
################################################################################

# ------------------------------------------------------------------------------
# Install packages
# ------------------------------------------------------------------------------
# install.packages("tidyverse")
# install.packages("rentrez")

# ------------------------------------------------------------------------------
# Load libraries
# ------------------------------------------------------------------------------
library(tidyverse)
library(rentrez)

# ------------------------------------------------------------------------------
# Load Dr. Boyd's list of taxa
# ------------------------------------------------------------------------------
boyd_taxa_df <- read_csv("data/bacterial_genome_entropy.csv")

# ------------------------------------------------------------------------------
# Helper Function: Get accession numbers for each provided assembly id
# ------------------------------------------------------------------------------
get_accession <- function(.assembly_name) {
  message(paste0("Getting assession number for ", .assembly_name))

  # Pause for 0.4 seconds to respect NCBI's API rate limit (max 3 requests/sec)
  Sys.sleep(0.4)

  # Search the NCBI Assembly database
  search_res <- entrez_search(db = "assembly",
                              term = paste0(.assembly_name, "[Assembly Name]"))

  # Return NA if NCBI couldn't find a match
  if (search_res$count == 0) {
    return(NA_character_)
  }

  # Fetch the summary data for the matching ID
  summary_res <- entrez_summary(db = "assembly",
                                id = search_res$ids[1])

  # Extract and return the standardized accession
  message(paste0("Assession number is ", summary_res$assemblyaccession))
  return(summary_res$assemblyaccession)
}

# ------------------------------------------------------------------------------
# Get accession numbers
# ------------------------------------------------------------------------------
boyd_taxa_df <- boyd_taxa_df |>
  mutate(accession = map_chr(assembly_id, get_accession))

# ------------------------------------------------------------------------------
# Write assembly accessions to a text file
# ------------------------------------------------------------------------------
data_folder  <- "../data"
assembly_acc <- boyd_taxa_df$accession
assembly_acc_file <- file.path(data_folder, "assembly_acc.txt")
writeLines(assembly_acc, assembly_acc_file)

# ------------------------------------------------------------------------------
# Construct NCBI datasets CLI command
# ------------------------------------------------------------------------------
zip_file <- file.path(data_folder, "ncbi_genomes.zip")
cli_command <- paste("datasets download genome accession --inputfile",
                     assembly_acc_file,
                     "--include genome --filename",
                     zip_file)

# ------------------------------------------------------------------------------
# Run the command
# ------------------------------------------------------------------------------
message("Starting NCBI download... This may take a few minutes...")
system(cli_command)

# ------------------------------------------------------------------------------
# Unzip the downloaded data package
# ------------------------------------------------------------------------------
extract_dir <- file.path(data_folder, "downloaded_genomes")
unzip(zip_file, exdir = extract_dir)
message("Download complete! Sequence files are in downloaded_genomes.")
