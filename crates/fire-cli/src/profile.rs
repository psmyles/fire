//! Every rule's settings for one image: its category's defaults with its type's changes, as the
//! rules give them (Lookout's docs/FORMAT.md), or the catalog's own defaults when no rules are
//! given.
//!
//! Every rule, its parameters and its defaults are in `rules-catalog.toml` ([`crate::rules`]).
//! The rules are read leniently, as asset-rules' `Rule::settings` reads them: a parameter the
//! rules leave out, or give a value the rule can't take, takes the catalog's default. `rules check`
//! reports what was passed over, and a checker refuses rules with errors before it gets here.

use asset_rules::catalog::RuleSettings;
use asset_rules::results::Severity;
use asset_rules::rules::EffectiveSetting;
use serde_json::{json, Map, Value};

use crate::messages as m;
use crate::rules::RuleId;

/// Every rule's settings, for one type of image or for the defaults.
#[derive(Clone, Debug, PartialEq)]
pub struct Profile {
    /// What they're for: the type's name, the category's defaults, or Fire's defaults.
    pub name: String,
    /// In [`RuleId::ALL`] order.
    rules: Vec<RuleSettings>,
}

impl Profile {
    /// Every rule at the catalog's default: what `check` uses without `--rules`.
    pub fn defaults() -> Profile {
        Profile {
            name: m::defaults_name(),
            rules: RuleId::ALL
                .iter()
                .map(|rule| rule.rule().defaults(None))
                .collect(),
        }
    }

    /// The settings the rules give an image: `settings` are its effective settings, by rule ID
    /// (asset-rules' `Matched::settings`). A rule they don't name is off.
    pub fn for_file(name: String, settings: &[(String, EffectiveSetting)]) -> Profile {
        let setting = |id: &str| settings.iter().find(|(rule, _)| rule == id).map(|(_, s)| s);
        Profile {
            name,
            rules: RuleId::ALL
                .iter()
                .map(|rule| rule.rule().settings(setting(rule.id())))
                .collect(),
        }
    }

    pub fn rule(&self, rule: RuleId) -> &RuleSettings {
        &self.rules[rule as usize]
    }

    /// The digest results record for the built-in defaults: of their settings, written out.
    pub fn defaults_digest() -> String {
        let defaults = Profile::defaults();
        let rules: Map<String, Value> = RuleId::ALL
            .iter()
            .map(|&rule| {
                let settings = defaults.rule(rule);
                (
                    rule.id().to_owned(),
                    json!({
                        "severity": settings.severity.as_str(),
                        "params": settings.params,
                    }),
                )
            })
            .collect();
        sha256(Value::Object(rules).to_string().as_bytes())
    }
}

/// How serious a rule's findings are, or `None` when it's off and isn't checked.
pub fn severity(settings: &RuleSettings) -> Option<Severity> {
    settings.severity.finding()
}

/// `sha256:<hex>`, as asset-rules writes a digest.
pub(crate) fn sha256(bytes: &[u8]) -> String {
    use sha2::{Digest, Sha256};
    let hex: String = Sha256::digest(bytes)
        .iter()
        .map(|byte| format!("{byte:02x}"))
        .collect();
    format!("sha256:{hex}")
}

#[cfg(test)]
mod tests {
    use asset_rules::rules::SettingSeverity;
    use serde_json::json;

    use super::*;
    use crate::rules::params;

    fn setting(severity: SettingSeverity, params: &[(&str, Value)]) -> EffectiveSetting {
        EffectiveSetting {
            severity,
            params: params
                .iter()
                .map(|(key, value)| ((*key).to_owned(), value.clone()))
                .collect(),
            note: None,
        }
    }

    #[test]
    fn the_rules_settings_apply_and_what_they_leave_out_is_the_catalogs() {
        let mut max = setting(SettingSeverity::Error, &[("max", json!(2048))]);
        max.note = Some("Quest budget for props.".to_owned());
        let profile = Profile::for_file(
            "Prop texture".to_owned(),
            &[
                ("texture.max_size".to_owned(), max),
                (
                    "texture.min_size".to_owned(),
                    setting(SettingSeverity::Warning, &[]),
                ),
                (
                    "texture.square".to_owned(),
                    setting(SettingSeverity::Info, &[("unknown", json!(1))]),
                ),
            ],
        );
        assert_eq!(profile.name, "Prop texture");
        let max = profile.rule(RuleId::MaxSize);
        assert_eq!(severity(max), Some(Severity::Error));
        assert_eq!(params::MaxSize::read(max).max, 2048);
        assert_eq!(max.note.as_deref(), Some("Quest budget for props."));
        // A parameter the rules leave out: the catalog's default.
        assert_eq!(params::MinSize::read(profile.rule(RuleId::MinSize)).min, 16);
        assert_eq!(severity(profile.rule(RuleId::Square)), Some(Severity::Info));
        // A rule the rules don't name is off, even one the catalog has on.
        assert_eq!(severity(profile.rule(RuleId::Format)), None);
    }

    #[test]
    fn a_parameter_the_rule_cant_take_is_the_catalogs() {
        let profile = Profile::for_file(
            "t".to_owned(),
            &[
                (
                    "texture.max_size".to_owned(),
                    setting(SettingSeverity::Warning, &[("max", json!("big"))]),
                ),
                (
                    "texture.min_size".to_owned(),
                    setting(SettingSeverity::Warning, &[("min", json!(0))]),
                ),
            ],
        );
        assert_eq!(
            params::MaxSize::read(profile.rule(RuleId::MaxSize)).max,
            4096
        );
        assert_eq!(
            params::MinSize::read(profile.rule(RuleId::MinSize)).min,
            16,
            "the right kind but out of range"
        );
    }

    /// Only rules about something Unity gets wrong whatever the policy are on by default.
    #[test]
    fn the_defaults_are_unitys_own_problems() {
        let defaults = Profile::defaults();
        let on: Vec<&str> = RuleId::ALL
            .into_iter()
            .filter(|&rule| severity(defaults.rule(rule)).is_some())
            .map(RuleId::id)
            .collect();
        assert_eq!(
            on,
            [
                "texture.psd_composite",
                "texture.format",
                "texture.color_profile"
            ]
        );
    }
}
