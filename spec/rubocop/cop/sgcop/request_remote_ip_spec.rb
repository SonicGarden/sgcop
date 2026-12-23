require 'spec_helper'

describe RuboCop::Cop::Sgcop::RequestRemoteIp do
  subject(:cop) { RuboCop::Cop::Sgcop::RequestRemoteIp.new }

  it 'request.remote_addrが呼ばれていたら警告' do
    expect_offense(<<~RUBY)
      def log
        logger.info request.remote_addr
                    ^^^^^^^^^^^^^^^^^^^ Sgcop/RequestRemoteIp: Use `request.remote_ip` instead of `request.remote_addr`.
      end
    RUBY
  end

  it 'request.ipが呼ばれていたら警告' do
    expect_offense(<<~RUBY)
      def log
        logger.info request.ip
                    ^^^^^^^^^^ Sgcop/RequestRemoteIp: Use `request.remote_ip` instead of `request.ip`.
      end
    RUBY
  end

  it 'request.remote_ipが呼ばれていたら警告なし' do
    expect_no_offenses(<<~RUBY)
      def log
        logger.info request.remote_ip
      end
    RUBY
  end

  it 'ブロック引数reqのipが呼ばれていたら、Rack::Requestでの書き方を添えて警告' do
    expect_offense(<<~RUBY)
      Rack::Attack.throttle('req/ip', limit: 100, period: 60) do |req|
        req.ip
        ^^^^^^ Sgcop/RequestRemoteIp: Use `remote_ip` instead of `req.ip`. If `req` is a `Rack::Request`, use `ActionDispatch::Request.new(req.env).remote_ip`.
      end
    RUBY
  end

  it 'ブロック引数requestのipが呼ばれていたら、Rack::Requestでの書き方を添えて警告' do
    expect_offense(<<~RUBY)
      Rack::Attack.blocklist('ip') do |request|
        blocked_ips.include?(request.ip)
                             ^^^^^^^^^^ Sgcop/RequestRemoteIp: Use `remote_ip` instead of `request.ip`. If `request` is a `Rack::Request`, use `ActionDispatch::Request.new(request.env).remote_ip`.
      end
    RUBY
  end

  it 'ローカル変数に入れたrequestのipが呼ばれていたら警告' do
    expect_offense(<<~RUBY)
      def call(env)
        request = Rack::Request.new(env)
        logger.info request.ip
                    ^^^^^^^^^^ Sgcop/RequestRemoteIp: Use `remote_ip` instead of `request.ip`. If `request` is a `Rack::Request`, use `ActionDispatch::Request.new(request.env).remote_ip`.
      end
    RUBY
  end

  it 'Rack::Requestからremote_ipを求めていたら警告なし' do
    expect_no_offenses(<<~RUBY)
      Rack::Attack.throttle('req/ip', limit: 100, period: 60) do |req|
        ActionDispatch::Request.new(req.env).remote_ip
      end
    RUBY
  end

  it 'リクエスト以外のipが呼ばれていたら警告なし' do
    expect_no_offenses(<<~RUBY)
      def log(server)
        logger.info server.ip
        logger.info access_log.ip
      end
    RUBY
  end
end
