# The maintenance toggle is linked from the dashboard. The hosting-lock
# toggle deliberately is NOT linked anywhere in the admin UI - it's only
# reachable by whoever has the /admin/site-lock URL directly. Both still
# require the same admin login as everything else in this namespace, so
# this is obscurity, not a separate permission tier - anyone who already
# has the admin password and finds this URL can flip it too.
class Admin::SiteSettingsController < Admin::BaseController
  def edit_maintenance
    @setting = SiteSetting.current
  end

  def update_maintenance
    SiteSetting.current.update!(maintenance_mode: params[:maintenance_mode] == "1")
    redirect_to admin_maintenance_path, notice: "Maintenance mode updated."
  end

  def edit_staff_fee
    @setting = SiteSetting.current
  end

  # Entered in whole rupees; ₹0 turns the fee (and the payment step) off.
  # Only affects new applications; anyone already mid-payment keeps the
  # amount they were shown.
  def update_staff_fee
    @setting = SiteSetting.current
    rupees = params[:staff_fee_rupees].to_s.strip
    unless rupees.match?(/\A\d{1,5}\z/) && @setting.update(staff_fee_paise: rupees.to_i * 100)
      flash.now[:alert] = "Enter a whole number of rupees, from 0 to 10,000."
      return render :edit_staff_fee, status: :unprocessable_entity
    end
    redirect_to admin_staff_fee_path, notice: "Staff registration fee updated to ₹#{rupees.to_i}."
  end

  def edit_hosting
    @setting = SiteSetting.current
  end

  def update_hosting
    SiteSetting.current.update!(hosting_expired: params[:hosting_expired] == "1")
    redirect_to admin_site_lock_path, notice: "Hosting lock updated."
  end
end
