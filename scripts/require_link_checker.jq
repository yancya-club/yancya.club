any(.[];
  .type == "required_status_checks" and
  any(.parameters.required_status_checks[]?; .context == "link-checker")
)
