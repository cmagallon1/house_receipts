class V1::ContractsController < ApplicationController
  rescue_from ActiveRecord::ExclusionViolation do |_e|
    render json: { errors: { base: [ Contract::OVERLAP_ERROR_MESSAGE ] } }, status: :unprocessable_content
  end

  # TODO: Create a module that will encapsulate the pagination logic and make it reusable in
  # other controllers. It must also handle invalid `page` cursors, which currently reach the
  # database unvalidated and cause a 500 (e.g. PG::DatetimeFieldOverflow, PG::DatatypeMismatch)
  def index
    options = { limit: 10, client_limit: 100 }
    @pagy, @records = pagy(:keyset, estate.contracts.order(start_date: :asc), **options)

    render json: {
      contracts: @records.map { attributes_for(it) },
      pagy: @pagy.data_hash(data_keys: %i[next_url limit])
    }, status: :ok
  end

  def show
    render json: { contract: attributes_for(contract) }, status: :ok
  end

  def create
    new_contract = estate.contracts.create!(contract_params)

    render json: { contract: attributes_for(new_contract) }, status: :created
  end

  def update
    contract.update!(contract_params)

    render json: { contract: attributes_for(contract) }, status: :ok
  end

  def destroy
    contract.destroy!
    head :no_content
  end

  private

  def attributes_for(record)
    {
      id: record.id,
      occupier_name: record.occupier_name,
      start_date: record.start_date,
      finish_date: record.finish_date,
      payment_method: record.payment_method,
      payment_day: record.payment_day
    }
  end

  def contract
    @contract ||= Current.user.contracts.find(params[:id])
  end

  def estate
    @estate ||= Current.user.estates.find(params[:estate_id])
  end

  def contract_params
    params.expect(contract: [ :occupier_name, :start_date, :finish_date, :payment_method, :payment_day ])
  end
end
