module ApplicationHelper
  # The public address of the site. Canonical links, social previews and
  # the sitemap always point here, even when the page is served from a
  # tunnel or localhost, so search engines only ever index one copy.
  SITE_URL = "https://pratibhafashions.in".freeze

  # The studio. Shown on the home page, footer and course page, and given
  # to search engines as structured data.
  STUDIO = {
    building: "Sadana Tower, 3rd Floor",
    street: "Plot 2, Zone II, MP Nagar",
    landmark: "Near Board Office Square",
    city: "Bhopal",
    region: "Madhya Pradesh",
    postcode: "462011",
    lat: 23.2314167,
    lng: 77.4332352
  }.freeze
  STUDIO_MAP_URL = "https://www.google.com/maps/search/?api=1&query=#{STUDIO[:lat]},#{STUDIO[:lng]}".freeze
  STUDIO_DIRECTIONS_URL = "https://www.google.com/maps/dir/?api=1&destination=#{STUDIO[:lat]},#{STUDIO[:lng]}".freeze
  STUDIO_EMBED_URL = "https://maps.google.com/maps?q=#{STUDIO[:lat]},#{STUDIO[:lng]}&z=17&output=embed".freeze

  def studio_address_lines
    [ STUDIO[:building], STUDIO[:street], STUDIO[:landmark], "#{STUDIO[:city]}, #{STUDIO[:region]} #{STUDIO[:postcode]}" ]
  end

  def studio_postal_address
    {
      "@type" => "PostalAddress",
      "streetAddress" => "#{STUDIO[:building]}, #{STUDIO[:street]}, #{STUDIO[:landmark]}",
      "addressLocality" => STUDIO[:city],
      "addressRegion" => STUDIO[:region],
      "postalCode" => STUDIO[:postcode],
      "addressCountry" => "IN"
    }
  end

  def studio_geo
    { "@type" => "GeoCoordinates", "latitude" => STUDIO[:lat], "longitude" => STUDIO[:lng] }
  end

  # Studio WhatsApp (the number people already message; not the API number).
  WHATSAPP_NUMBER = "918839164902".freeze

  # Link that opens a WhatsApp chat with a starter message for this page.
  def whatsapp_url
    course_page = request.path.start_with?("/course", "/pay-balance", "/my-receipts")
    text = if course_page
      "Namaste Pratibha Fashions, I'd like to know more about the fashion designing course."
    else
      "Namaste Pratibha Fashions, I have an enquiry."
    end
    "https://wa.me/#{WHATSAPP_NUMBER}?text=#{ERB::Util.url_encode(text)}"
  end

  # Text on the course page that changes when the visitor picks a
  # different batch (registration_controller.js swaps it in place).
  def batch_text(key, value)
    tag.span(value, data: { batch_text: key })
  end

  # Google Tag Manager container for traffic analytics.
  GTM_ID = "GTM-W4LFDR4Q".freeze

  # Analytics run on the live site only, so local testing and ngrok
  # previews don't pollute the traffic numbers. ANALYTICS=1 forces it on
  # (e.g. to check the tag locally).
  def analytics_enabled?
    Rails.env.production? || ENV["ANALYTICS"] == "1"
  end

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
