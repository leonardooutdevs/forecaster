require 'rails_helper'

RSpec.describe ApplicationController do
  describe 'forecast channel token meta tag' do
    let(:token_regex) { /name="forecast-channel-token" content="([0-9a-f-]+)"/i }
    let(:uuid_regex) { /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i }

    context 'when the layout renders the meta tag' do
      before { get '/' }

      it { expect(response.body).to match(token_regex) }
    end

    context 'when the token format is a UUID' do
      before { get '/' }

      let(:token) { response.body[token_regex, 1] }

      it { expect(token).to match(uuid_regex) }
    end

    context 'when called twice in sequence' do
      let(:tokens) do
        get '/'
        first = response.body[token_regex, 1]
        get '/'
        second = response.body[token_regex, 1]
        [first, second]
      end

      it { expect(tokens.first).not_to eq(tokens.last) }
    end
  end
end
