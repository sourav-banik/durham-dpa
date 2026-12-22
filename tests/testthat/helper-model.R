library(testthat)

for (file in c("affordability", "billing", "mortgage", "property_tax",
               "scenarios", "sensitivity", "summary")) {
  source(test_path("..", "..", "R", paste0(file, ".R")), local = TRUE)
}

config <- test_path("..", "..", "config")
rules <- read.csv(file.path(config, "rules.csv"))
costs <- read.csv(file.path(config, "costs.csv"))
households <- read.csv(file.path(config, "scenarios.csv"))
buyer <- subset(households, household == "B")
