module AdminHelper
  # Rebuilds the current URL with some query params changed — used for
  # pagination and the sortable date column header. request.query_parameters
  # is a plain Hash already, so it's safe to merge without strong params.
  def admin_page_link(overrides)
    url_for(request.query_parameters.merge(overrides))
  end
end
