class ApplicationController < ActionController::Base
  include Pundit::Authorization
  include Pagy::Method

  include Authentication
  include Breadcrumbable

  class UserProfileIsPrivateError < StandardError; end

  rescue_from UserProfileIsPrivateError, with: :handle_user_profile_is_private

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  # allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  after_action :verify_authorized, except: [ :root ]

  def root
    if authenticated?
      redirect_to feed_path
    else
      redirect_to join_path
    end
  end

  private

  # Whether the request was made from the given collection's show page.
  # Relies on @referrer_action being set by the action.
  def referred_from_collection?(collection)
    return false if @referrer_action.blank? || collection.blank?

    @referrer_action[:controller] == "collections" &&
      @referrer_action[:action] == "show" &&
      @referrer_action[:slug] == collection.to_param &&
      @referrer_action[:user_id] == collection.user.to_param
  end
  helper_method :referred_from_collection?

  def pundit_user
    resume_session && current_user
  end

  def handle_user_profile_is_private
    redirect_to root_path
  end

  def preload_user_collections_for_select
    Current.collections_for_select ||= begin
      if authenticated?
        current_user.collections.order(name: :asc).select(:id, :name).to_a
      else
        []
      end
    end
  end
end
