# Extra response headers for an API that may be reached by a browser.
Rails.application.config.action_dispatch.default_headers.merge!(
  "X-Frame-Options" => "DENY",
  "X-Content-Type-Options" => "nosniff",
  "Referrer-Policy" => "no-referrer",
  "X-Permitted-Cross-Domain-Policies" => "none",
  "Content-Security-Policy" => "default-src 'none'"
)
