require "prawn"

# Renders a one-page PDF receipt for a paid registration. Used by
# RegistrationMailer (as an email attachment) and by
# Registrations::ReceiptsController (the public download link sent in
# the WhatsApp message).
class ReceiptPdf
  include ActionView::Helpers::NumberHelper

  def self.render(registration)
    new(registration).render
  end

  # Several receipts in one PDF, one per page, oldest first.
  def self.render_all(registrations)
    Prawn::Document.new(page_size: "A4", margin: 56) do |pdf|
      setup_fonts(pdf)
      registrations.each_with_index do |registration, i|
        pdf.start_new_page if i > 0
        new(registration).draw(pdf)
      end
    end.render
  end

  # The Rupee sign (₹) isn't in Prawn's built-in AFM fonts (Windows-1252
  # based) — DejaVu Sans is bundled in the repo specifically for this.
  def self.setup_fonts(pdf)
    pdf.font_families.update(
      "DejaVu" => {
        normal: FONT_DIR.join("DejaVuSans.ttf").to_s,
        bold: FONT_DIR.join("DejaVuSans-Bold.ttf").to_s
      }
    )
    pdf.font "DejaVu"
  end

  def initialize(registration)
    @registration = registration
    @batch = registration.batch
  end

  FONT_DIR = Rails.root.join("app/assets/fonts/pdf")
  LOGO_PATH = Rails.root.join("app/assets/images/pratibha-icon.png")

  def render
    Prawn::Document.new(page_size: "A4", margin: 56) do |pdf|
      self.class.setup_fonts(pdf)
      draw(pdf)
    end.render
  end

  def draw(pdf)
    pdf.image LOGO_PATH.to_s, at: [ 0, pdf.cursor ], height: 40
    pdf.indent(52) do
      pdf.fill_color "4B0F1F"
      pdf.text "Pratibha Fashions", size: 22, style: :bold
      pdf.fill_color "000000"
      pdf.move_down 2
      pdf.text "Payment receipt", size: 12, color: "6D5347"
    end
    pdf.move_down 20
    pdf.stroke_color "CCCCCC"
    pdf.stroke_horizontal_rule
    pdf.move_down 20

    pdf.text "Receipt: #{registration.receipt}", size: 11
    pdf.text "Date: #{registration.paid_at&.strftime("%d %b %Y, %I:%M %p") || "—"}", size: 11
    pdf.move_down 16

    pdf.table(details_rows, width: pdf.bounds.width, cell_style: { borders: [], padding: [ 4, 0 ] }) do
      column(0).font_style = :bold
      column(0).width = 160
    end

    pdf.move_down 20
    pdf.stroke_horizontal_rule
    pdf.move_down 16

    pdf.text "Total paid: ₹#{number_with_delimiter(registration.paid_toward_batch_paise / 100)}", size: 13, style: :bold
    if registration.balance_due_paise > 0
      pdf.text "Balance due: ₹#{number_with_delimiter(registration.balance_due_paise / 100)}", size: 11
    else
      pdf.text "Fully paid — no balance due", size: 11
    end
    pdf.move_down 24

    pdf.text "Sawaal ho toh 88391 64902 par call ya WhatsApp kijiye.", size: 10, color: "6D5347"
    pdf.text "Registration amount is non-refundable.", size: 9, color: "9B7A63"
    pdf.move_down 10
    pdf.text "Receipt dobara chahiye? pratibhafashions.in/my-receipts par apna mobile number daaliye.", size: 9, color: "9B7A63"
  end

  private

  attr_reader :registration, :batch

  def details_rows
    [
      [ "Name", registration.name ],
      [ "Phone", registration.phone ],
      [ "Batch", batch.name ],
      [ "Preferred slot", registration.preferred_slot ]
    ]
  end

end
