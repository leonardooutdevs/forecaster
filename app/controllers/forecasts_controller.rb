class ForecastsController < ApplicationController
  MAX_INPUT_LENGTH = 200

  def show
    @result = ForecastQuery.call(_address_param, _zip_param)
  end

  private

  def _address_param
    params[:address].to_s[0, MAX_INPUT_LENGTH]
  end

  def _zip_param
    params[:zip].to_s[0, MAX_INPUT_LENGTH]
  end
end
