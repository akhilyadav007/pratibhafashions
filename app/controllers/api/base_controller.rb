# Deliberately not a subclass of ApplicationController: that class
# carries `allow_browser versions: :modern`, which would apply to our
# own fetch() calls too (fine) but is the wrong check entirely for a
# JSON API — CSRF is skipped instead, and abuse is bounded with
# rate_limit per action.
class Api::BaseController < ActionController::Base
  skip_forgery_protection
end
