################################################################################
# Save MIGA results to genome_df
################################################################################

# ------------------------------------------------------------------------------
# Set paths
# ------------------------------------------------------------------------------
project_dir <- "miga_project_06_04"
genome_df <- read_csv("data/bacterial_genome_accessions.csv")

# ------------------------------------------------------------------------------
# Extract MiGA results
# ------------------------------------------------------------------------------
essential_dir <- file.path(project_dir,
                           "data",
                           "07.annotation",
                           "01.function",
                           "01.essential")

parse_miga_results <- function(accession, essential_dir) {

  miga_accession <- gsub("\\.", "_", accession)

  ess_dir   <- file.path(essential_dir, paste0(miga_accession, ".ess"))
  json_path <- file.path(essential_dir, paste0(miga_accession, ".json"))
  log_path  <- file.path(ess_dir, "log")
  faa_path  <- file.path(essential_dir, paste0(miga_accession, ".ess.faa"))

  # --- Parse JSON for stats ---------------------------------------------------
  stats <- list(completeness = NA_real_,
                contamination = NA_real_,
                quality       = NA_real_)

  if (file.exists(json_path)) {
    j <- jsonlite::read_json(json_path)
    stats$completeness  <- j$stats$completeness[[1]]
    stats$contamination <- j$stats$contamination[[1]]
    stats$quality       <- j$stats$quality
  }

  # --- Parse .ess.faa for detected genes --------------------------------------
  detected_genes <- character(0)

  if (file.exists(faa_path)) {
    headers <- readLines(faa_path) |> stringr::str_subset("^>")
    detected_genes <- stringr::str_extract(headers, "(?<=\\|).+$") |>
      unique() |>
      na.omit()
  }

  # --- Parse log for gene counts, missing, multicopy --------------------------
  n_essential_found <- NA_integer_
  n_essential_total <- NA_integer_
  missing_genes     <- character(0)
  multicopy_genes   <- character(0)

  if (file.exists(log_path)) {
    log_lines <- readLines(log_path)

    found_line <- grep("Essential genes found:", log_lines, value = TRUE)
    if (length(found_line) > 0) {
      counts <- regmatches(found_line, regexpr("\\d+/\\d+", found_line))
      parts  <- strsplit(counts, "/")[[1]]
      n_essential_found <- as.integer(parts[1])
      n_essential_total <- as.integer(parts[2])
    }

    multicopy_start <- grep("^! Multiple copies:", log_lines)
    missing_start   <- grep("^! Missing genes:",   log_lines)

    if (length(missing_start) > 0) {
      missing_lines <- log_lines[(missing_start + 1):length(log_lines)]
      missing_lines <- missing_lines[grepl("^!\\s{2,}", missing_lines)]
      missing_genes <- trimws(sub("^!\\s+([^:]+):.*", "\\1", missing_lines))
    }

    if (length(multicopy_start) > 0) {
      end_idx  <- if (length(missing_start) > 0) missing_start - 1 else length(log_lines)
      mc_lines <- log_lines[(multicopy_start + 1):end_idx]
      mc_lines <- mc_lines[grepl("^!\\s{2,}", mc_lines)]
      multicopy_genes <- trimws(sub("^!\\s+\\d+\\s+(\\S+):.*", "\\1", mc_lines))
    }
  }

  tibble::tibble(
    accession         = accession,
    completeness      = stats$completeness,
    contamination     = stats$contamination,
    quality           = stats$quality,
    n_essential_found = n_essential_found,
    n_essential_total = n_essential_total,
    detected_genes    = list(detected_genes),
    missing_genes     = list(missing_genes),
    multicopy_genes   = list(multicopy_genes)
  )
}

# ------------------------------------------------------------------------------
# Run across all accessions
# ------------------------------------------------------------------------------
miga_results <- purrr::map(
  genome_df$accession,
  \(acc) parse_miga_results(acc, essential_dir)
) |>
  purrr::list_rbind()

# ------------------------------------------------------------------------------
# Find core essential genes present in ALL genomes
# ------------------------------------------------------------------------------
detected_per_genome <- miga_results$detected_genes

core_genes <- purrr::reduce(detected_per_genome, intersect)

cat(length(core_genes), "core genes present in all", nrow(genome_df), "genomes\n")
cat(paste(sort(core_genes), collapse = "\n"))

# ------------------------------------------------------------------------------
# Join stats back to genome_df
# ------------------------------------------------------------------------------
genome_df <- genome_df |>
  dplyr::left_join(
    miga_results |> dplyr::select(-detected_genes, -missing_genes, -multicopy_genes),
    by = "accession"
  )
