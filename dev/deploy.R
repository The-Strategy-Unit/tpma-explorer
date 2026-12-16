# Avoid deployment if an env var is missing
get_env_var <- function(env_var) {
  env_val <- Sys.getenv(env_var, unset = NA)
  if (is.na(env_val)) {
    stop("Missing required env var: ", env_var)
  }
  env_val
}

# Prod deploy should get the latest version of inputs data
get_data_version <- function(
  repo = "The-Strategy-Unit/nhp_data",
  remove_patch = TRUE # vX.Y not vX.Y.Z
) {
  url <- glue::glue("https://github.com/{repo}/releases/latest")
  req <- httr2::request(url)
  resp <- httr2::req_perform(req)
  release_url <- httr2::resp_url(resp)
  version <- release_url |> stringr::str_replace(".*/tag/", "")
  stopifnot(stringr::str_detect(version, "^v\\d{1,}\\.\\d{1,}\\.\\d{1,}$"))

  if (remove_patch) {
    version <- version |> stringr::str_remove("\\.\\d{1,}$")
  }

  version
}

deploy <- function(type = c("dev", "prod")) {
  type <- match.arg(type)

  # prod details
  withr::local_envvar(
    AZ_CONTAINER_INPUTS = get_env("AZ_CONTAINER_INPUTS"),
    AZ_STORAGE_EP = get_env("AZ_STORAGE_EP"),
    AZ_TENANT_ID = get_env("AZ_TENANT_ID"),
    BASELINE_YEAR = get_env("BASELINE_YEAR"),
    DATA_VERSION = get_data_version(),
    FEEDBACK_FORM_URL = get_env("FEEDBACK_FORM_URL"),
    OPENPLAN_API_APP_ID = get_env("OPENPLAN_API_APP_ID"),
    OPENPLAN_API_URI = get_env("OPENPLAN_API_URI")
  )
  app_id <- "f0025bb8-958d-47a6-b7a3-bd73c2382749"
  app_name <- "tpma-explorer"
  app_title <- "Explore opportunities to reduce hospital care"

  if (type == "dev") {
    withr::local_envvar(NHP_INPUTS_DATA_VERSION = "dev")
    app_id <- "88d5cbd8-23cc-43b7-93c5-e7c03b7c8182"
    app_name <- paste0(app_name, "-dev")
    app_title <- paste(app_title, "(dev)")
  }

  rsconnect::deployApp(
    appName = app_name,
    appTitle = app_title,
    server = "connect.strategyunitwm.nhs.uk",
    appId = app_id,
    appFiles = c(
      "R",
      "inst",
      "NAMESPACE",
      "DESCRIPTION",
      "app.R"
    ),
    envVars = c(
      "AZ_CONTAINER_INPUTS",
      "AZ_STORAGE_EP",
      "AZ_TENANT_ID",
      "BASELINE_YEAR",
      "DATA_VERSION",
      "FEEDBACK_FORM_URL",
      "OPENPLAN_API_APP_ID",
      "OPENPLAN_API_URI"
    ),
    lint = FALSE,
    forceUpdate = TRUE
  )
}

# Deploy development version between releases to
# https://connect.strategyunitwm.nhs.uk/tpma-explorer-dev/
deploy(type = "dev")

# Deploy on release to
# https://connect.strategyunitwm.nhs.uk/tpma-explorer/
deploy(type = "prod")
