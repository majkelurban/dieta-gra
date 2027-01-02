# The supplements checklist: tick what you took today, manage the list, track the stock and get a warning
# (and a "add to shopping list" button) when it runs low. The work is done by Supplements:: services.
class SupplementsController < ApplicationController
  before_action :require_module

  def index
    @status = Supplements::DayStatus.call(user: Current.user, date: FoodLog::Entries.today_for(Current.user))
    @open_lists = Current.user.shopping_lists.where(status: "open").order(created_at: :desc).limit(3).to_a
  end

  def new
    @supplement = Current.user.supplements.build(morning_units: 1)
  end

  def create
    result = Supplements::Save.call(user: Current.user, **supplement_params)
    return redirect_to supplements_path, notice: t("supplements.saved"), status: :see_other if result.success?

    @supplement = result.supplement
    render :new, status: :unprocessable_content
  end

  def edit
    @supplement = Current.user.supplements.active.find(params[:id])
  end

  def update
    record = Current.user.supplements.active.find(params[:id])
    result = Supplements::Save.call(user: Current.user, supplement: record, **supplement_params)
    return redirect_to supplements_path, notice: t("supplements.saved"), status: :see_other if result.success?

    @supplement = result.supplement
    render :edit, status: :unprocessable_content
  end

  def destroy
    record = Current.user.supplements.active.find(params[:id])
    Supplements::Archive.call(user: Current.user, supplement: record)
    redirect_to supplements_path, notice: t("supplements.archived"), status: :see_other
  end

  def toggle
    record = Current.user.supplements.active.find(params[:id])
    result = Supplements::Toggle.call(user: Current.user, supplement: record, slot: params[:slot].to_s, date: parse_date(params[:date]))
    redirect_back_or_to supplements_path, status: :see_other, **(result.success? ? {} : { alert: t("supplements.toggle_failed") })
  end

  # Ticks a whole time of day as taken; when everything there is already taken, unticks it all.
  def take_group
    date = parse_date(params[:date])
    result = Supplements::TakeGroup.call(user: Current.user, time_of_day: params[:time_of_day].to_s, date:)
    redirect_back_or_to supplements_path, status: :see_other, **(result.success? ? {} : { alert: t("supplements.toggle_failed") })
  end

  def restock
    record = Current.user.supplements.active.find(params[:id])
    result = Supplements::Restock.call(user: Current.user, supplement: record, quantity: params[:quantity])
    redirect_to supplements_path, status: :see_other, **(result.success? ? { notice: t("supplements.restocked", name: record.name) } : { alert: t("supplements.restock_failed") })
  end

  # "Dopisz do zakupów": the supplement goes on the chosen open shopping list (param list_id), else the newest.
  def shop
    record = Current.user.supplements.active.find(params[:id])
    lists = Current.user.shopping_lists.where(status: "open")
    list = params[:list_id].present? ? lists.find(params[:list_id].to_s) : lists.order(created_at: :desc).first
    return redirect_to supplements_path, alert: t("pantry.no_open_list"), status: :see_other if list.nil?

    result = Shopping::AddItem.call(user: Current.user, list:, name: record.name, unit: "piece")
    redirect_to supplements_path, status: :see_other,
                **(result.success? ? { notice: t("pantry.shopped", name: record.name, list: list.name) } : { alert: t("pantry.shop_failed") })
  end

  private

  def parse_date(raw)
    raw.present? ? Date.iso8601(raw.to_s) : FoodLog::Entries.today_for(Current.user)
  rescue Date::Error
    nil
  end

  def require_module
    head :not_found unless Current.user.module_enabled?(:supplements)
  end

  def supplement_params
    params.expect(supplement: %i[name dose morning_units noon_units evening_units stock reorder_days]).to_h.symbolize_keys
  end
end
