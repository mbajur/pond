class CollectionsController < ApplicationController
  helper Fedipub::ServerHelper

  before_action :authenticate_user!, only: %i[new update destroy]

  def index
    ensure_public_profile!
    authorize Collection

    add_breadcrumb(find_user.fedipub_actor.short_at_address, user_path(find_user))

    @page_title = "Collections by #{find_user}"
    @actor = find_user.fedipub_actor
    @collections = policy_scope(find_user.collections).regular.all.recently_changed_first
    @inbox = policy_scope(find_user.collections).find_inbox

    respond_to do |format|
      format.html { render Views::Collections::Index.new(collections: @collections, inbox: @inbox, user: find_user) }
      format.activitypub { render "fedipub/server/actors/show", formats: [ :activitypub ] }
    end
  end

  def show
    ensure_public_profile!
    @collection = find_collection
    authorize @collection

    add_breadcrumb(find_user.to_s, user_path(find_user))
    add_breadcrumb(@collection.name, user_collection_path(@collection.user, @collection))

    set_meta_tags @collection
    @pagy, @pins = pagy(policy_scope(@collection.pins.order(id: :desc).includes(:user, pinable: [ :screenshot_attachment, :thumb_attachment ])))

    @actor = @collection.fedipub_actor
    Current.collection = @collection

    respond_to do |format|
      format.html { render Views::Collections::Show.new(collection: @collection, pins: @pins, pagy: @pagy) }
      format.activitypub { render "fedipub/server/actors/show", formats: [ :activitypub ] }
    end
  end

  def new
    @collection = Collection.new
    authorize @collection, :create?

    render Views::Collections::New.new(collection: @collection)
  end

  def create
    @collection = Collection.new(collection_params)
    authorize @collection

    @collection.user = current_user
    @collection.generate_slug
    @collection.generate_username

    respond_to do |format|
      format.turbo_stream do
        if @collection.save
          redirect_to user_collection_path(@collection.user, @collection), notice: "Collection created"
        else
          render turbo_stream: turbo_stream.replace("collection_form", text: "xxx")
        end
      end
    end
  end

  def update
    @collection = policy_scope(current_user.collections).find_by_slug!(params[:slug])
    authorize @collection

    respond_to do |format|
      format.turbo_stream do
        if @collection.update(collection_params)
          redirect_to user_collection_path(@collection.user, @collection), notice: "Collection updated"
        else
          render turbo_stream: turbo_stream.replace("collection_form", text: "xxx")
        end
      end
    end
  end

  def pin
    @pin = Pin.new
    @collection = policy_scope(Collection).find(params[:id])
    authorize @collection, :connect?

    render Views::Pins::New.new(pin: @pin, pinable: @collection)
  end

  def destroy
    @collection = policy_scope(current_user.collections).find_by_slug!(params[:slug])
    authorize @collection

    @collection.destroy!

    redirect_to user_path(current_user), notice: "Collection deleted"
  end

  def follow
    @collection = policy_scope(Collection).find_by_slug!(params[:slug])
    authorize @collection, :follow?

    Users::Follower.new(actor: current_user, target: @collection).call

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: user_path(@collection.user), notice: "You are now following #{@collection.name}." }
    end
  end

  def unfollow
    @collection = policy_scope(Collection).find_by_slug!(params[:slug])
    authorize @collection, :unfollow?

    Users::Unfollower.new(actor: current_user, target: @collection).call

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: user_path(@collection.user), notice: "You have unfollowed #{@collection.name}." }
    end
  end

  private

  def collection_params
    params.require(:collection).permit(:name, :description, :private)
  end

  def find_user
    @find_user ||= User.find_by_username!(params[:user_id])
  end

  def find_collection
    @find_collection ||= policy_scope(find_user.collections).find_by_slug!(params[:slug])
  end

  def ensure_public_profile!
    if find_user.private? && (!authenticated? || current_user.id != find_user.id)
      raise UserProfileIsPrivateError.new("This user's profile is private.")
    end
  end
end
