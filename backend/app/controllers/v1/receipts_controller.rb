class V1::ReceiptsController < ApplicationController
  def index
    options = { limit: 10, client_limit: 100 }
    @pagy, @records = pagy(:keyset, contract.receipts.order(id: :asc), **options)

    render json: {
      receipts: @records.map { attributes_for(it) },
      pagy: @pagy.data_hash(data_keys: %i[next_url limit])
    }, status: :ok
  end

  def show
    render json: { receipt: attributes_for(receipt) }, status: :ok
  end

  def create
    new_receipt = contract.receipts.create!(receipt_params)

    render json: { receipt: attributes_for(new_receipt) }, status: :created
  end

  def update
    receipt.update!(receipt_params)

    render json: { receipt: attributes_for(receipt) }, status: :ok
  end

  def destroy
    receipt.destroy!
    head :no_content
  end

  private

  def attributes_for(record)
    {
      id: record.id,
      expedition_date: record.expedition_date,
      amount: record.amount,
      amount_in_words: record.amount_in_words,
      notes: record.notes
    }
  end

  def receipt
    @receipt ||= Current.user.receipts.find(params[:id])
  end

  def contract
    @contract ||= Current.user.contracts.find(params[:contract_id])
  end

  def receipt_params
    params.expect(receipt: [ :expedition_date, :amount, :notes ])
  end
end
