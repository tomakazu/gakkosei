class ApplicationController < ActionController::Base
  AUTH_COOKIE = :auth_token

  before_action :authenticate_request

  attr_reader :current_user

  def current_profile
    @current_profile ||= current_user&.profile
  end
  helper_method :current_profile

  private

  def authenticate_request
    authenticate_optional
    return if performed?

    render json: { error: "Unauthorized" }, status: :unauthorized unless current_user
  end

  # Works out current_user from the Bearer header, or else from the auth cookie.
  def authenticate_optional
    @current_user = user_from_header
    return if @current_user

    @current_user = user_from_cookie
    reject_untrusted_origin if @current_user
  end

  def user_from_header
    user_from_token(request.headers["Authorization"].to_s.split(" ").last)
  end

  def user_from_cookie
    user_from_token(cookies[AUTH_COOKIE])
  end

  def user_from_token(token)
    return nil if token.blank?

    decoded = JsonWebToken.decode(token)
    decoded && User.find_by(id: decoded[:user_id])
  end

  # CSRF protection. Browsers attach the cookie to requests made by any site, so
  # a cookie-authenticated write must come from one of our own frontends.
  def reject_untrusted_origin
    return if request.get? || request.head?
    return if Rails.configuration.x.frontend_origins.include?(request.origin)

    render json: { error: "Origin not allowed" }, status: :forbidden
  end
end
