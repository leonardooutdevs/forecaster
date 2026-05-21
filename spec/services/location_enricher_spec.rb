require 'rails_helper'

RSpec.describe LocationEnricher do
  describe '.call' do
    describe 'call' do
      subject(:result) { described_class.call(location) }

      let(:zip_code) { ResolveLocation::ZipCode.new(digits: '94103', format: :us) }
      let(:location) { ResolveLocation::Location.new(zip_code: zip_code, latitude: nil, longitude: nil) }

      context 'when location already has coordinates' do
        let(:location) { ResolveLocation::Location.new(zip_code: zip_code, latitude: 37.77, longitude: -122.41) }

        it { expect(result).to eq(location) }
      end

      context 'when a US zip resolves via Geocoder with USA suffix' do
        before do
          Geocoder::Lookup::Test.add_stub('94103, USA', [{ 'latitude' => 37.77, 'longitude' => -122.41 }])
        end

        it { expect([result.latitude, result.longitude]).to eq([37.77, -122.41]) }
      end

      context 'when a BR zip resolves via Geocoder with Brasil suffix' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '01304001', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub('01304001, Brazil', [{ 'latitude' => -23.55, 'longitude' => -46.65 }])
        end

        it { expect([result.latitude, result.longitude]).to eq([-23.55, -46.65]) }
      end

      context 'when a BR zip falls back to ViaCEP and geocodes the city' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '13844277', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub('13844277, Brazil', [])
          stub_request(:get, "#{LocationEnricher::VIACEP_URL}/13844277/json/").to_return(
            status: 200,
            body: { localidade: 'Mogi Guaçu', uf: 'SP' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
          Geocoder::Lookup::Test.add_stub('Mogi Guaçu, SP, Brazil', [{ 'latitude' => -22.36, 'longitude' => -46.94 }])
        end

        it { expect([result.latitude, result.longitude]).to eq([-22.36, -46.94]) }
      end

      context 'when geocoder errors and the BR fallback also fails' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '99999999', format: :br) }

        before do
          allow(Geocoder).to receive(:search).and_raise(Geocoder::Error)
          stub_request(:get, "#{LocationEnricher::VIACEP_URL}/99999999/json/").to_return(status: 404)
        end

        it { expect(result.latitude).to be_nil }
      end

      context 'when ViaCEP returns a city but Geocoder fails on the city query' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '13844277', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub('13844277, Brazil', [])
          stub_request(:get, "#{LocationEnricher::VIACEP_URL}/13844277/json/").to_return(
            status: 200,
            body: { localidade: 'Mogi Guaçu', uf: 'SP' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
          allow(Geocoder).to receive(:search).with('Mogi Guaçu, SP, Brazil').and_raise(Geocoder::Error)
          allow(Geocoder).to receive(:search).with('13844277, Brazil').and_return([])
        end

        it { expect(result.latitude).to be_nil }
      end

      context 'when a US zip fails Geocoder and ViaCEP is skipped' do
        before do
          Geocoder::Lookup::Test.add_stub('94103, USA', [])
        end

        it { expect(result.latitude).to be_nil }
      end

      context 'when ViaCEP returns an erro payload (invalid CEP)' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '00000000', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub('00000000, Brazil', [])
          stub_request(:get, "#{LocationEnricher::VIACEP_URL}/00000000/json/").to_return(
            status: 200,
            body: { erro: 'true' }.to_json,
            headers: { 'Content-Type' => 'application/json' }
          )
        end

        it { expect(result.latitude).to be_nil }
      end

      context 'when ViaCEP times out' do
        let(:zip_code) { ResolveLocation::ZipCode.new(digits: '13844277', format: :br) }

        before do
          Geocoder::Lookup::Test.add_stub('13844277, Brazil', [])
          stub_request(:get, "#{LocationEnricher::VIACEP_URL}/13844277/json/").to_timeout
        end

        it { expect(result.latitude).to be_nil }
      end
    end
  end
end
