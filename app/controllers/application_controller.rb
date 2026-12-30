class ApplicationController < ActionController::Base
  before_action :authenticate_request

  attr_reader :current_user

  def current_profile
    @current_profile ||= current_user&.profile
  end
  helper_method :current_profile

  private

  def authenticate_request
    @current_user = user_from_token
    render json: { error: "Unauthorized" }, status: :unauthorized unless @current_user
  end

  def authenticate_optional
    @current_user = user_from_token
  end

  def user_from_token
    header = request.headers["Authorization"]
    return nil if header.blank?

    decoded = JsonWebToken.decode(header.split(" ").last)
    decoded && User.find_by(id: decoded[:user_id])
  end
end