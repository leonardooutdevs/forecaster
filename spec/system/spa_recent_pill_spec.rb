require 'rails_helper'

RSpec.describe 'SPA recent searches pill', type: :system do
  specify 'no pills render when there are no recent searches in the session' do
    visit '/'

    expect(page).to have_css('form[data-controller~="segmented-control"]')
    expect(page).not_to have_css('nav[data-controller="recent-pill"]')
  end
end
