class PagesController < ApplicationController
  def home
    @batch = Batch.active.first
    # Falls back to the standard fee/booking split if there's ever no
    # active batch, so the landing page's price text still renders
    # something sane instead of crashing.
    @fees_rupees = (@batch&.fees_paise || 1_000_000) / 100
    @booking_rupees = (@batch&.booking_paise || 200_000) / 100
    @balance_rupees = @fees_rupees - @booking_rupees
    @batch_name = @batch&.name || "November batch"
    @batch_start_label = @batch&.starts_on&.strftime("%-d %b") || "Nov"
    @seat_limit = @batch&.seat_limit || 50
    @duration_months = @batch&.duration_months || 3
  end
end
