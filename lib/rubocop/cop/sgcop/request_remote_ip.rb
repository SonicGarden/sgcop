# frozen_string_literal: true

module RuboCop
  module Cop
    module Sgcop
      # request.remote_ipの適切な使用を確認する。
      # request.ipとrequest.remote_addrは、CDNやロードバランサーを経由すると中継サーバーのIPを返すことがある。
      #
      # @example
      #   # bad
      #   request.remote_addr
      #   request.ip
      #
      #   # good
      #   request.remote_ip
      #
      #   # bad
      #   Rack::Attack.throttle('req/ip', limit: 100, period: 1.minute) { |req| req.ip }
      #
      #   # good
      #   Rack::Attack.throttle('req/ip', limit: 100, period: 1.minute) do |req|
      #     ActionDispatch::Request.new(req.env).remote_ip
      #   end
      class RequestRemoteIp < Base
        MSG = 'Use `request.remote_ip` instead of `request.%<method>s`.'
        # Rack::Requestにはremote_ipが無いため、変数で受けたリクエストには置き換え方も案内する
        MSG_VARIABLE = 'Use `remote_ip` instead of `%<variable>s.%<method>s`. ' \
                       'If `%<variable>s` is a `Rack::Request`, ' \
                       'use `ActionDispatch::Request.new(%<variable>s.env).remote_ip`.'
        RESTRICT_ON_SEND = %i[ip remote_addr].freeze

        def_node_matcher :request_method?, <<~PATTERN
          (send (send nil? :request) _)
        PATTERN

        def_node_matcher :request_variable, <<~PATTERN
          (send (lvar ${:req :request}) _)
        PATTERN

        def on_send(node)
          if request_method?(node)
            add_offense(node, message: format(MSG, method: node.method_name))
          elsif (variable = request_variable(node))
            add_offense(node, message: format(MSG_VARIABLE, variable:, method: node.method_name))
          end
        end
      end
    end
  end
end
