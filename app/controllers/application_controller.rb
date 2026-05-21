class ApplicationController < ActionController::Base
  stale_when_importmap_changes

  before_action :_ensure_session_id
  before_action :_assign_channel_token

  private

  def _ensure_session_id
    session[:_touch] = true
  end

  def _assign_channel_token
    @channel_token = SecureRandom.uuid
  end
end
