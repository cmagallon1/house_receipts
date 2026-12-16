class V1::EstatesController < ApplicationController
  def index
    options = { limit: 10, client_limit: 100 }
    @pagy, @records = pagy(:keyset, Current.user.estates.includes(:address).order(id: :asc), **options)

    render json: {
        estates: @records.map { attributes_for(it) },
        pagy: @pagy.data_hash(data_keys: %i[next_url limit])
    }, status: :ok
  end

  def show
    render json: { estate: attributes_for(estate) }, status: :ok
  end

  def create
    new_estate = Current.user.estates.new(estate_params)
    new_estate.build_address(address_params) if address_params.present?
    new_estate.save!

    render json: { estate: attributes_for(new_estate) }, status: :created
  end

  def update
    estate.assign_attributes(estate_params)
    estate.address.assign_attributes(address_params) if address_params.present?
    estate.save!

    render json: { estate: attributes_for(estate) }, status: :ok
  end

  def destroy
    estate.destroy!
    head :no_content
  end

  private

  def attributes_for(record)
    {
      id: record.id,
      price: record.price,
      description: record.description,
      address: {
        street: record.address.street,
        city: record.address.city,
        postal_code: record.address.postal_code,
        country: record.address.country
      }
    }
  end

  def estate
    @estate ||= Current.user.estates.find(params[:id])
  end

  def estate_params
    params.require(:estate).permit(:price, :description)
  end

  def address_params
    params.require(:estate).permit(address: %i[street city country postal_code])[:address] || {}
  end
end
