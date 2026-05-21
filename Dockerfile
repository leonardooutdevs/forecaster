ARG RUBY_VERSION=4.0.5
FROM docker.io/library/ruby:$RUBY_VERSION-slim

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential git pkg-config libyaml-dev \
      libsqlite3-dev sqlite3 \
      chromium chromium-driver \
      curl tzdata && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

ENV CUPRITE_CHROME_PATH=/usr/bin/chromium

WORKDIR /rails

COPY Gemfile Gemfile.lock* ./
RUN bundle install

COPY . .

EXPOSE 3000

CMD ["bin/rails", "server", "-b", "0.0.0.0"]
