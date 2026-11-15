# Serve the web app manifest (public/site.webmanifest) with its proper type.
Rack::Mime::MIME_TYPES[".webmanifest"] = "application/manifest+json"
