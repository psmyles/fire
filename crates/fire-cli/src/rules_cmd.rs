//! `fire-cli rules check`, `rules explain` and `rules catalog`: Asset Check's commands for the
//! technical artist who writes the rules (`rules.json` and its category files).
//!
//! `check` and `explain` are asset-rules' own, so every checker's `rules` commands say the same
//! thing about the same rules and the same file. `check` lists the problems in the rules, reading
//! the categories fire-cli checks against its catalog, and exits 2 on an error and 1 on a warning
//! (Lookout's docs/CHECKERS.md), so a CI step that runs it stops on either. `explain` says how a
//! file is checked: its category, its type and why, and its mode. `catalog` prints this tool's
//! catalog, which Lookout reads.

use std::path::{Path, PathBuf};

use asset_rules::git::Repo;
use asset_rules::rules::{check_exit_code, check_report, LoadError, NoProperties, RulesRepo};
use asset_rules::Context;

use crate::console::{say, warn};
use crate::messages as m;
use crate::tool;

/// Loads the rules at `path`, saying why when they can't be loaded and, for rules too new for
/// this tool, what to update.
pub fn load(path: &Path) -> Result<RulesRepo, String> {
    RulesRepo::load(path).map_err(|error| load_problem(path, &error))
}

/// Why the rules at `path` couldn't be loaded, and what to update if they're too new.
pub fn load_problem(path: &Path, error: &LoadError) -> String {
    let mut problem = m::rules_unreadable(&path.display().to_string(), &error.error.to_string());
    if let Some(finding) = error.too_old(&tool()) {
        problem = format!("{problem}\n{}\n{}", finding.what, finding.how);
    }
    problem
}

/// `rules check`: the exit code.
pub fn check(path: &Path) -> u8 {
    let rules = match load(path) {
        Ok(rules) => rules,
        Err(problem) => {
            warn(&problem);
            return 2;
        }
    };
    let problems = rules.problems(&[crate::rules::catalog()]);
    say(check_report(&problems).trim_end());
    let mut code = check_exit_code(&problems);
    if let Some(finding) = rules.too_old(&tool()) {
        say(&finding.what);
        say(&finding.how);
        code = code.max(1);
    }
    code
}

/// `rules catalog`: the category this tool provides and every rule it checks, as JSON, with this
/// tool's version.
pub fn catalog() -> u8 {
    say(crate::rules::catalog()
        .to_json(env!("FIRE_VERSION"))
        .trim_end());
    0
}

/// `rules explain`: 0 once the rules load.
pub fn explain(path: &Path, files: &[PathBuf]) -> u8 {
    let rules = match load(path) {
        Ok(rules) => rules,
        Err(problem) => {
            warn(&problem);
            return 2;
        }
    };
    let ctx = context();
    for (index, file) in files.iter().enumerate() {
        if index > 0 {
            say("");
        }
        let absolute = std::path::absolute(file).unwrap_or_else(|_| file.clone());
        let text = asset_rules::rules::explain(&rules, &ctx, &absolute, &mut NoProperties);
        say(text.trim_end());
    }
    0
}

/// The repository the current folder is in, for the paths files are matched by. Outside one,
/// the current folder stands for the project's root.
pub fn context() -> Context {
    Repo::discover(Path::new("."))
        .and_then(|repo| repo.context())
        .unwrap_or_else(|_| Context {
            repo_root: std::path::absolute(".").unwrap_or_default(),
            branch: None,
        })
}
