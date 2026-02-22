class LocationsController < ApplicationController
  before_action :set_location, only: [:show, :edit, :update, :destroy]

  def index
    @locations = current_user.locations.recent
    
    if params[:search].present?
      @locations = @locations.where('name ILIKE ? OR address ILIKE ?', "%#{params[:search]}%", "%#{params[:search]}%")
    end
    
    if params[:sort] == 'score'
      @locations = @locations.by_score
    end
  end

  def show
    @audit_reports = @location.audit_reports.recent
    @latest_audit = @location.latest_audit_report
    @reviews = @location.reviews.recent.limit(10)
  end

  def new
    @location = current_user.locations.build
  end

  def create
    @location = current_user.locations.build(location_params)

    if @location.save
      # Trigger initial audit
      Geo::AuditJob.perform_later(@location)
      
      redirect_to @location, notice: 'Location was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @location.update(location_params)
      redirect_to @location, notice: 'Location was successfully updated.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @location.destroy
    redirect_to locations_url, notice: 'Location was successfully deleted.'
  end

  private

  def set_location
    @location = current_user.locations.find(params[:id])
  end

  def location_params
    params.require(:location).permit(:name, :address, :category, :external_id, :map_provider)
  end
end
