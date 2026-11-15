# sitemap.xml for search engines: the public, indexable pages only.
class SitemapsController < ApplicationController
  PAGES = [
    { path: "/", priority: "1.0", changefreq: "weekly" },
    { path: "/course", priority: "0.9", changefreq: "weekly" },
    { path: "/work-with-us", priority: "0.7", changefreq: "monthly" },
    { path: "/investors", priority: "0.6", changefreq: "monthly" },
    { path: "/careers", priority: "0.6", changefreq: "monthly" }
  ].freeze

  def show
    @pages = PAGES
    respond_to { |format| format.xml }
  end
end
