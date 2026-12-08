class StaffApplicationsController < ApplicationController
  rate_limit to: 10, within: 10.minutes, only: :start_payment,
             with: -> { redirect_to careers_pay_path(params[:receipt]), alert: "Bahut zyada attempts ho gaye. Thodi der baad phir try kijiye." }
  rate_limit to: 5, within: 10.minutes, only: :create,
             with: -> {
               @staff_application = StaffApplication.new(staff_application_params)
               flash.now[:alert] = "Bahut zyada attempts ho gaye. Thodi der baad phir try kijiye."
               render :new, status: :too_many_requests
             }

  def new
    @staff_application = StaffApplication.new
    @fee_rupees = SiteSetting.current.staff_fee_rupees
  end

  def create
    # Honeypot: a real visitor never sees or fills this field (hidden
    # off-screen). A bot that fills every field trips it. Pretend
    # success without saving anything, so the bot doesn't learn to
    # look for a different tell.
    if params[:nickname].present?
      return redirect_to careers_thanks_path
    end

    @staff_application = StaffApplication.build_with_fee(staff_application_params)
    if @staff_application.save
      if @staff_application.fee_required?
        send_to_payment(@staff_application)
      else
        StaffApplicationMailer.new_application(@staff_application).deliver_later
        redirect_to careers_thanks_path
      end
    else
      @fee_rupees = SiteSetting.current.staff_fee_rupees
      render :new, status: :unprocessable_entity
    end
  end

  # "Complete your registration fee" page: where a failed or abandoned
  # payment lands, with a button to try again.
  def pay
    @staff_application = StaffApplication.find_by!(receipt: params[:receipt])
    redirect_to careers_thanks_path(receipt: @staff_application.receipt) if @staff_application.payment_paid?
  end

  def start_payment
    application = StaffApplication.find_by!(receipt: params[:receipt])
    return redirect_to careers_thanks_path(receipt: application.receipt) if application.payment_paid?

    send_to_payment(application)
  end

  def thanks
    @paid_application = StaffApplication.find_by(receipt: params[:receipt]) if params[:receipt].present?
    @paid_application = nil unless @paid_application&.payment_paid?
  end

  private

  # Opens the Razorpay page for this application's fee. One Payment Link
  # per application: a retry reuses it (Razorpay lets a link be paid until
  # it succeeds), so there are never duplicate links or applications.
  def send_to_payment(application)
    if application.razorpay_payment_link_url.blank?
      link = RazorpayPaymentLink.create(
        amount: application.fee_paise,
        description: "Staff registration fee",
        reference_id: application.receipt,
        callback_url: staff_payment_callback_url(application),
        name: application.name,
        phone: application.phone
      )
      application.update!(razorpay_payment_link_id: link["id"], razorpay_payment_link_url: link["short_url"])
    end
    application.update!(payment_status: "pending") if application.payment_failed?
    redirect_to application.razorpay_payment_link_url, allow_other_host: true
  rescue Razorpay::Error => e
    Rails.logger.error("[Razorpay] staff fee link failed: #{e.class} #{e.message}")
    redirect_to careers_pay_path(application.receipt), alert: "Payment page abhi nahi khul paya. Kripya dobara try kijiye."
  end

  def staff_application_params
    params.require(:staff_application).permit(
      :name, :phone, :email, :city, :role, :years_experience,
      :current_work, :skills, :expected_salary, :portfolio_url, :about
    )
  end
end
