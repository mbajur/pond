# frozen_string_literal: true

class Views::Collections::New < Views::Base
  include Phlex::Rails::Helpers::TurboFrameTag

  def initialize(collection:)
    @collection = collection
  end

  def view_template
    turbo_frame_tag :remote_dialog_content, loading: :lazy, data: { remote_dialog_target: "frame" } do
      DialogHeader do
        DialogTitle { "Add Collection" }
        DialogDescription { "Pick a name, description and settings for your new collection" }
      end

      DialogMiddle do
        render Components::Collections::Form.new(collection: @collection, form_id: :new_collection_dialog_form)
      end

      DialogFooter do
        Button(variant: :outline, data: { action: "click->dialog#close" }) { "Cancel" }
        Button(type: "submit", form: "new_collection_dialog_form") { "Create collection" }
      end
    end
  end
end
