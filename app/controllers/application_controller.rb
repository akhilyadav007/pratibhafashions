class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # Admin::BaseController skips this, so the admin panel always works
  # regardless of these switches - otherwise no one could turn them off.
  before_action :enforce_site_status

  private

  def current_admin
    @current_admin ||= AdminUser.find_by(id: session[:admin_user_id])
  end
  helper_method :current_admin

  # The batch currently taking registrations, for page furniture (e.g. the
  # footer) that shows up on pages other than the homepage.
  def current_batch
    return @current_batch if defined?(@current_batch)
    @current_batch = Batch.active.first
  end
  helper_method :current_batch

  NUMBER_WORDS = %w[zero one two three four five six seven eight nine ten eleven twelve].freeze

  def number_words(n)
    NUMBER_WORDS[n] || n.to_s
  end
  helper_method :number_words

  def enforce_site_status
    settings = SiteSetting.current
    if settings.hosting_expired?
      render "pages/hosting_expired", status: :service_unavailable
    elsif settings.maintenance_mode? && !current_admin
      # A signed-in admin sees the real site, so registrations can be
      # tested end to end while visitors still get the maintenance page.
      # Deliberately not done for hosting_expired above.
      render "pages/maintenance", status: :service_unavailable
    end
  end
end
