class Admin::ClassSlotsController < Admin::BaseController
  def index
    @slots = ClassSlot.in_order
    @new_slot = ClassSlot.new
  end

  def create
    @new_slot = ClassSlot.new(label: params.dig(:class_slot, :label).to_s.strip,
                              position: (ClassSlot.maximum(:position) || 0) + 1)
    if @new_slot.save
      redirect_to admin_class_slots_path, notice: "Timing added."
    else
      @slots = ClassSlot.in_order
      flash.now[:alert] = @new_slot.errors.full_messages.to_sentence
      render :index, status: :unprocessable_entity
    end
  end

  def update
    slot = ClassSlot.find(params[:id])
    slot.update!(active: !slot.active?)
    redirect_to admin_class_slots_path,
      notice: "#{slot.label} is now #{slot.active? ? "shown" : "hidden"} on the registration form."
  end

  def destroy
    slot = ClassSlot.find(params[:id])
    slot.destroy
    redirect_to admin_class_slots_path, notice: "Timing removed. Existing registrations keep theirs."
  end
end
