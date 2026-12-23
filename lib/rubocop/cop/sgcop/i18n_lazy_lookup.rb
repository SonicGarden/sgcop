# frozen_string_literal: true

require 'active_support'
require 'active_support/core_ext/string/inflections'

module RuboCop
  module Cop
    module Sgcop
      # Checks for places where I18n explicit keys should be used instead of lazy lookup.
      #
      # This cop enforces explicit key usage in controllers, components and views.
      #
      # In private and protected controller methods, lazy lookups are reported but not
      # autocorrected, because Rails resolves them with the action name at runtime.
      #
      # @safety
      #   Autocorrection is unsafe because the generated key may not exist. In controllers,
      #   Rails falls back from `books.create.foo` to `books.foo`. Methods inherited by another
      #   controller or component are looked up under that subclass's own path.
      #
      # @example EnforcedStyle: explicit (default)
      #   # en.yml
      #   # en:
      #   #   book_component:
      #   #     title: Book Title
      #
      #   # bad - in app/components/book_component.rb
      #   class BookComponent < ViewComponent::Base
      #     def title
      #       t('.title')
      #     end
      #   end
      #
      #   # good
      #   class BookComponent < ViewComponent::Base
      #     def title
      #       t('book_component.title')
      #     end
      #   end
      #
      #   # bad - in app/views/books/index.html.erb (checked via erblint)
      #   <%= t('.title') %>
      #
      #   # good
      #   <%= t('books.index.title') %>
      #
      class I18nLazyLookup < Base
        include ConfigurableEnforcedStyle
        include VisibilityHelp
        extend AutoCorrector

        MSG = 'Use %<style>s key for better maintainability.'

        RESTRICT_ON_SEND = %i[translate t].freeze

        def_node_matcher :translate_call?, <<~PATTERN
          (send nil? {:translate :t} ${sym_type? str_type?} ...)
        PATTERN

        def on_send(node)
          translate_call?(node) do |key_node|
            enforced_style = cop_config['EnforcedStyle']&.to_sym || :explicit
            case enforced_style
            when :lazy
              handle_lazy_style(node, key_node)
            when :explicit
              handle_explicit_style(node, key_node)
            end
          end
        end

        private

        def handle_lazy_style(node, key_node)
          key = key_node.value
          return if key.to_s.start_with?('.')

          context = detect_context(node)
          return if context.nil? || runtime_scope?(context)

          unscoped_key = key.to_s.split('.').last
          return unless key == "#{key_scope(context)}.#{unscoped_key}"

          add_offense(key_node, message: format(MSG, style: 'lazy lookup')) do |corrector|
            corrector.replace(key_node, "'.#{unscoped_key}'")
          end
        end

        def handle_explicit_style(node, key_node)
          key = key_node.value
          return unless key.to_s.start_with?('.')

          context = detect_context(node)
          return unless context

          add_offense(key_node, message: format(MSG, style: 'explicit')) do |corrector|
            corrector.replace(key_node, "'#{key_scope(context)}#{key}'") unless runtime_scope?(context)
          end
        end

        # Non-public controller methods are not actions, so the scope depends on
        # whichever action calls them.
        def runtime_scope?(context)
          context[:type] == :controller && node_visibility(context[:method_node]) != :public
        end

        def detect_context(node)
          processed_source = node.source_range.source_buffer
          file_path = processed_source.name

          # Check for views
          return detect_view_context(node, file_path) if file_path.include?('app/views/')

          # Check for components
          return detect_component_context(node, file_path) if file_path.include?('app/components/')

          # Check for controllers
          detect_controller_context(node)
        end

        def detect_controller_context(node)
          action_node = node.each_ancestor(:def).first
          return unless action_node

          controller_node = node.each_ancestor(:class).first
          return unless controller_node && controller_node.identifier.source.end_with?('Controller')

          { type: :controller, class_node: controller_node, method_node: action_node }
        end

        def detect_view_context(_node, file_path)
          # Extract view path like "books/index" from "app/views/books/index.html.erb"
          view_path = extract_path_after(file_path, 'app/views/')
          return unless view_path

          { type: :view, view_path: }
        end

        def detect_component_context(node, file_path)
          # Template files (e.g. erb) have no class/def AST nodes, so derive the
          # scope from the file path like detect_view_context does.
          return detect_component_template_context(file_path) unless file_path.end_with?('.rb')

          # Find the class definition
          class_node = node.each_ancestor(:class).first
          return unless class_node

          # Find the method definition
          method_node = node.each_ancestor(:def).first
          return unless method_node

          { type: :component, class_node:, method_node: }
        end

        def detect_component_template_context(file_path)
          # Extract component path like "book_component" from
          # "app/components/book_component.html.erb"
          component_path = extract_path_after(file_path, 'app/components/')
          return unless component_path

          { type: :component_template, component_path: }
        end

        # Extract the extension-less path that follows +prefix+, e.g.
        # ("app/views/books/index.html.erb", "app/views/") => "books/index"
        def extract_path_after(file_path, prefix)
          match = file_path.match(%r{#{Regexp.escape(prefix)}(.+?)(?:\.[^/]+)*$})
          match && match[1]
        end

        def key_scope(context)
          case context[:type]
          when :controller
            controller_path = qualified_class_name(context[:class_node]).delete_suffix('Controller').underscore
            "#{controller_path.tr('/', '.')}.#{context[:method_node].method_name}"
          when :view
            template_scope(context[:view_path])
          when :component
            qualified_class_name(context[:class_node]).underscore.tr('/', '.')
          when :component_template
            # Sidecar directory: "book_component/book_component" belongs to BookComponent
            template_scope(context[:component_path].sub(%r{(?<=\A|/)([^/]+)/\1\z}, '\1'))
          end
        end

        # Same conversion as Rails and ViewComponent: "books/_form" => "books.form"
        def template_scope(path)
          path.gsub(%r{/_?}, '.')
        end

        def qualified_class_name(class_node)
          class_name = class_node.identifier.source
          module_name = class_node.parent_module_name

          module_name == 'Object' ? class_name : "#{module_name}::#{class_name}"
        end
      end
    end
  end
end
