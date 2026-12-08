require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "the company home page renders its sections and links to the course and careers" do
    get root_path
    assert_response :success
    assert_select "#services"
    assert_select "#tenders"
    assert_select "#contact"
    assert_select "canvas", count: 0 # no background animation
    assert_select "a[href=?]", course_path
    assert_select "a[href=?]", careers_path
  end

  test "the nav drops studio/designer/work and calls the staff form Careers" do
    get root_path
    assert_select "header.nav nav a[href*=studio]", count: 0
    assert_select "header.nav nav a[href*=designer]", count: 0
    assert_select "header.nav nav a[href$='#work']", count: 0
    assert_select "header.nav nav a[href=?]", careers_path, text: "Careers"
  end

  test "course page renders every section" do
    get course_path
    assert_response :success
    assert_select "#course"
    assert_select "#studio"
    assert_select "#designer"
    assert_select "#work"
    assert_select "#register"
  end

  test "work with us is a partnerships page that also points job seekers to careers" do
    get work_with_us_path
    assert_response :success
    assert_select "h1", /something together/
    assert_select "[data-controller~=enquiry]"
    assert_select "a[href=?]", careers_path, minimum: 1
  end

  test "investors page renders with an enquiry form and a disclaimer" do
    get investors_path
    assert_response :success
    assert_select "h1", /designer-led house/
    assert_select "#investor-form [data-controller~=enquiry]"
    assert_match "not an offer or solicitation", response.body
  end

  test "the receipts link is only in the course nav, not on company pages" do
    get root_path
    assert_select "header.nav a[href=?]", my_receipts_path, count: 0
    get course_path
    assert_select "header.nav nav a[href=?]", my_receipts_path
  end

  test "home shows the company line, the new headline and Pratibha's bio" do
    get root_path
    assert_select ".x-eyebrow", "The Company"
    assert_select ".x-brandname", "Pratibha Fashions"
    assert_select "h1", /The company of Manufacturing & Fashion designing skill classes/
    assert_select "#designer", /40/
    assert_match "celebrity styling", response.body
  end

  test "every nav link is reachable from the phone menu button" do
    get root_path
    assert_select "header.nav[data-controller=menu] button.nav-toggle[aria-controls=site-menu][aria-expanded=false]"
    assert_select "header.nav nav#site-menu a", count: 6
  end

  test "Get a quote leads to the contact form from every company page" do
    get root_path
    assert_select "header.nav a.btn[href='#contact']"
    [ investors_path, work_with_us_path ].each do |path|
      get path
      assert_select "header.nav a.btn[href=?]", root_path(anchor: "contact")
    end
  end

  test "private investment terms never appear on the site" do
    [ root_path, investors_path, work_with_us_path ].each do |path|
      get path
      assert_no_match(/18000|18,000|150000|1,50,000|monthly interest|% profit/, response.body)
    end
  end

  test "work with us shows the team, and class photos are on home and course" do
    get work_with_us_path
    assert_select "#team h3", "Aniket Doyre"
    assert_select "#team h3", "Chandni Dhakariya"
    assert_select "#team h3", "Jay Prajapati"
    [ root_path, course_path ].each do |path|
      get path
      assert_select "#classes img", count: 3
    end
  end

  test "every page credits the website developer, and stats keep their real numbers in the HTML" do
    [ root_path, course_path, investors_path ].each do |path|
      get path
      assert_select "footer .site-credit a[href=?]", "http://akhilyadav.in/"
    end
    get root_path
    assert_select ".x-numbers-grid b[data-count='20']", "20"
    assert_select "h1.x-words .w", minimum: 5
  end

  test "home opens with the cinematic film: titles, four scenes, one h1" do
    get root_path
    assert_select ".film[data-controller=cinema] .film-intro"
    assert_select ".film .scene[data-cinema-target=scene]", count: 4
    assert_select ".scene-depth .depth-frame", count: 5
    assert_select "h1", count: 1
    assert_select "[data-controller~=tilt3d]", count: 0
  end

  test "work with us introduces the technology partner" do
    get work_with_us_path
    assert_select "#technology-partner h2", "Akhil Yadav."
    assert_select "#technology-partner img[src*=team-akhil-yadav]"
    assert_select "#technology-partner a[href=?]", "http://akhilyadav.in/"
  end

  test "investors page lists the investors with their photos" do
    get investors_path
    assert_select "#our-investors .x-person", count: 6
    assert_select "#our-investors h3", "Pratibha Yadav"
    assert_select "#our-investors h3", "Shankar Singh Yadav & Meera Bai Yadav"
    assert_select "#our-investors h3", "Ranjeet Singh Yadav"
    assert_select "#our-investors h3", "Manveer Yadav"
    assert_select "#our-investors h3", "Neetu Tyagi"
    assert_select "#our-investors h3", "Priya Tiwari"
    assert_match "Prriyafashionevents", response.body
    assert_select "#our-investors img[alt='Priya Tiwari'][src*=investor-priya-tiwari]"
  end

  test "a floating WhatsApp button is on every public page with a fitting message" do
    get root_path
    assert_select "a.wa-float[href^=?]", "https://wa.me/918839164902?text=", count: 1
    assert_match "I%20have%20an%20enquiry", css_select("a.wa-float").first["href"]
    get course_path
    assert_match "fashion%20designing%20course", css_select("a.wa-float").first["href"]
    [ careers_path, investors_path, work_with_us_path ].each do |path|
      get path
      assert_select "a.wa-float[aria-label]", count: 1
    end
  end

  test "every page's footer shows the accepted online payment methods" do
    [ root_path, course_path, careers_path, investors_path ].each do |path|
      get path
      assert_select "footer .pay-strip", /Secure online payments accepted/
      assert_select "footer .pay-logos svg[aria-label=?]", "Visa"
      assert_select "footer .pay-logos svg[aria-label=?]", "Mastercard"
      assert_select "footer .pay-logos li[title=UPI]"
      assert_select "footer .pay-by", /Razorpay/
    end
  end

  test "the nav links to work with us and investors on every page" do
    [ root_path, course_path, careers_path ].each do |path|
      get path
      assert_select "header.nav nav a[href=?]", work_with_us_path, text: "Work with us"
      assert_select "header.nav nav a[href=?]", investors_path, text: "Investors"
    end
  end

  test "the booked step has a receipt download link and the updated receipt wording" do
    get course_path

    assert_select "a[data-registration-target=receiptLink][download]"
    assert_match "aapke WhatsApp ya email par aa jayegi", response.body
  end

  test "prices shown on the page come from the active batch, not a hardcoded amount" do
    batches(:november).update!(fees_paise: 1_500_000, booking_paise: 400_000)

    get course_path

    assert_response :success
    text = css_select("body").text.squish
    assert_includes text, "₹15,000"
    assert_includes text, "₹4,000"
    assert_includes text, "₹11,000" # balance
  end

  test "with several batches open, the course form lets visitors choose, and full ones can't be picked" do
    future = Batch.create!(name: "February 2027", starts_on: Date.new(2027, 2, 1), seat_limit: 30,
                           fees_paise: 1_200_000, booking_paise: 300_000, duration_months: 3, active: true)
    full = Batch.create!(name: "Weekend 2027", starts_on: Date.new(2027, 1, 10), seat_limit: 1,
                         fees_paise: 900_000, booking_paise: 100_000, duration_months: 3, active: true)
    full.registrations.create!(name: "Paid Person", phone: "9000000077", amount_paise: 100_000,
                               receipt: Registration.generate_receipt, status: "paid")

    get course_path
    assert_select "select[data-registration-target=batchField] option", count: 3
    assert_select "option[value=?][data-booking=?]", future.id.to_s, "3,000"
    assert_select "option[value=?][disabled]", full.id.to_s
    assert_select "option[selected][value=?]", future.id.to_s # the next upcoming batch with seats
    assert_select ".eyebrow", /3 batches open/
    assert_select "footer", /3 batches open/
  end

  test "with no open batch, the course form says registration is closed" do
    Batch.update_all(active: false)
    get course_path
    assert_response :success
    assert_select ".err.show", /koi batch registration ke liye khula nahi/
    assert_select "button[data-action='registration#toPay']", count: 0
  end

  test "the pay-balance page renders" do
    get pay_balance_path
    assert_response :success
    assert_select "[data-controller=balance]"
  end

  test "returning students can find receipts from the nav, the registration section and the booked step" do
    get course_path

    assert_select "header.nav nav a[href=?]", my_receipts_path, text: "Download my payment receipts"
    assert_select "#register a[href=?]", my_receipts_path, minimum: 3 # step 1, step 3, aside
    assert_select "header.nav a.receipts-bar[href=?]", my_receipts_path, text: /Download my payment receipts/
    assert_select "header.nav a.brand[href=?]", root_path
    assert_select "#register a[href=?]", pay_balance_path, count: 0 # receipt spots never point at the balance page
  end
end
