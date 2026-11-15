module ApplicationHelper
  # The public address of the site. Canonical links, social previews and
  # the sitemap always point here, even when the page is served from a
  # tunnel or localhost, so search engines only ever index one copy.
  SITE_URL = "https://pratibhafashions.in".freeze

  DEFAULT_TITLE = "Pratibha Fashions — Manufacturing & Fashion Designing Classes".freeze
  DEFAULT_DESCRIPTION = "Pratibha Fashions, Bhopal: garment manufacturing for school uniform and government tenders, " \
                        "costume and designer wear, and fashion designing classes by award-winning designer Pratibha Yadav.".freeze

  def page_title
    content_for?(:title) ? content_for(:title) : DEFAULT_TITLE
  end

  def page_description
    content_for?(:description) ? content_for(:description) : DEFAULT_DESCRIPTION
  end

  # Pages that should stay out of search results (receipts, payments,
  # thank-you pages) set content_for :robots, "noindex".
  def page_robots
    content_for?(:robots) ? content_for(:robots) : "index, follow, max-image-preview:large"
  end

  def indexable_page?
    !page_robots.include?("noindex")
  end

  def canonical_url
    SITE_URL + (request.path == "/" ? "/" : request.path.chomp("/"))
  end

  def absolute_site_url(path)
    SITE_URL + path
  end

  # Renders a JSON-LD <script> for structured data (schema.org).
  def json_ld(data)
    tag.script(data.to_json.html_safe, type: "application/ld+json")
  end
end
