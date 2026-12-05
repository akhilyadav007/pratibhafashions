require "test_helper"

class SeoTest < ActionDispatch::IntegrationTest
  test "home has the new title, description, canonical, social tags and organisation data" do
    get root_path
    assert_select "title", "Pratibha Fashions — Manufacturing & Fashion Designing Classes"
    assert_select "meta[name=description][content*=?]", "fashion designing classes"
    assert_select "link[rel=canonical][href=?]", "https://pratibhafashions.in/"
    assert_select "meta[property='og:image'][content=?]", "https://pratibhafashions.in/og-image.jpg"
    assert_select "script[type='application/ld+json']", /"LocalBusiness"/
    assert_select "html[lang=en-IN]"
  end

  test "the studio address and map are on the home page and in the structured data" do
    get root_path
    assert_match "Sadana Tower", response.body
    assert_select "#visit iframe[src*=?]", "23.2314167,77.4332352"
    assert_select "#visit a[href*=?]", "maps/dir"
    assert_select "script[type='application/ld+json']", /"postalCode":"462011"/
    assert_select "script[type='application/ld+json']", /"GeoCoordinates"/
    assert_select "footer", /MP Nagar, Bhopal 462011/
  end

  test "the Google tag is first in <head> on the live site, and absent elsewhere" do
    get root_path
    assert_select "script[src*=googletagmanager]", count: 0 # not in dev/test

    ENV["ANALYTICS"] = "1"
    begin
      [ root_path, course_path, investors_path ].each do |path|
        get path
        assert_select "script[src=?]", "https://www.googletagmanager.com/gtm.js?id=GTM-W4LFDR4Q", count: 1
        assert_match(/<head>\s*(<%#.*?%>\s*)?<script async src="https:\/\/www.googletagmanager.com/m, response.body)
      end
    ensure
      ENV.delete("ANALYTICS")
    end
  end

  test "favicons point at the Pratibha logo, not the old red dot" do
    get root_path
    assert_select "link[rel=icon][href='/favicon.ico']"
    assert_select "link[rel=apple-touch-icon][href='/apple-touch-icon.png']"
    assert_select "link[href='/icon.svg']", count: 0
  end

  test "course page has its own title and Course structured data" do
    get course_path
    assert_select "title", /Fashion Designing Course in Bhopal/
    assert_select "link[rel=canonical][href=?]", "https://pratibhafashions.in/course"
    assert_select "script[type='application/ld+json']", /"Course"/
  end

  test "private pages are kept out of search results" do
    get my_receipts_path
    assert_select "meta[name=robots][content*=noindex]"
    assert_select "link[rel=canonical]", count: 0
    get pay_balance_path
    assert_select "meta[name=robots][content*=noindex]"
  end

  test "sitemap lists the public pages on the real domain" do
    get sitemap_path
    assert_response :success
    assert_equal "application/xml", response.media_type
    assert_includes response.body, "<loc>https://pratibhafashions.in/</loc>"
    assert_includes response.body, "<loc>https://pratibhafashions.in/course</loc>"
    assert_not_includes response.body, "admin"
  end
end
