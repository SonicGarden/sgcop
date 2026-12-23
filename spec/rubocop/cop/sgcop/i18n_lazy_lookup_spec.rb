# frozen_string_literal: true

require 'spec_helper'

describe RuboCop::Cop::Sgcop::I18nLazyLookup do
  subject(:cop) { described_class.new(config) }

  let(:config) do
    RuboCop::Config.new(
      'Sgcop/I18nLazyLookup' => {
        'EnforcedStyle' => enforced_style,
      }
    )
  end

  context 'EnforcedStyle: explicit (default)' do
    let(:enforced_style) { 'explicit' }

    context 'コントローラー' do
      it 'lazy lookupを使用している場合は警告される' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('.success')
                                               ^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('books.create.success')
            end
          end
        RUBY
      end

      it '明示的なキーを使用している場合は警告されない' do
        expect_no_offenses(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('books.create.success')
            end
          end
        RUBY
      end

      it 'プライベートメソッド内では警告のみで自動修正しない' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            private

            def helper_method
              t('.success')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_no_corrections
      end

      it 'private より前の public メソッドは自動修正される' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              t('.success')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end

            private

            def helper_method; end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BooksController < ApplicationController
            def create
              t('books.create.success')
            end

            private

            def helper_method; end
          end
        RUBY
      end

      it 'private def のメソッド内では自動修正しない' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            private def helper_method
              t('.success')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_no_corrections
      end

      it 'private :name で指定したメソッド内では自動修正しない' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def helper_method
              t('.success')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end
            private :helper_method
          end
        RUBY

        expect_no_corrections
      end

      it 'protected メソッド内では自動修正しない' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            protected

            def helper_method
              t('.success')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_no_corrections
      end

      it '名前空間をドット区切りのキーに修正する' do
        expect_offense(<<~RUBY, 'app/controllers/admin/books_controller.rb')
          class Admin::BooksController < ApplicationController
            def create
              t('.created')
                ^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Admin::BooksController < ApplicationController
            def create
              t('admin.books.create.created')
            end
          end
        RUBY
      end

      it 'module で囲んだ名前空間もドット区切りのキーに修正する' do
        expect_offense(<<~RUBY, 'app/controllers/admin/books_controller.rb')
          module Admin
            class BooksController < ApplicationController
              def create
                t('.created')
                  ^^^^^^^^^^ Use explicit key for better maintainability.
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module Admin
            class BooksController < ApplicationController
              def create
                t('admin.books.create.created')
              end
            end
          end
        RUBY
      end

      it '複数階層のキーを保持する' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              t('.errors.blank')
                ^^^^^^^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BooksController < ApplicationController
            def create
              t('books.create.errors.blank')
            end
          end
        RUBY
      end
    end

    context 'ビュー' do
      it 'テンプレートのパスからキーを組み立てる' do
        expect_offense(<<~RUBY, 'app/views/admin/books/index.html.erb')
          t('.title')
            ^^^^^^^^ Use explicit key for better maintainability.
        RUBY

        expect_correction(<<~RUBY)
          t('admin.books.index.title')
        RUBY
      end

      it 'パーシャルは先頭のアンダースコアを除いたキーに修正する' do
        expect_offense(<<~RUBY, 'app/views/books/_form.html.erb')
          t('.title')
            ^^^^^^^^ Use explicit key for better maintainability.
        RUBY

        expect_correction(<<~RUBY)
          t('books.form.title')
        RUBY
      end
    end

    context 'コンポーネント' do
      it 'lazy lookupを使用している場合は警告される' do
        expect_offense(<<~RUBY, 'app/components/book_component.rb')
          class BookComponent < ViewComponent::Base
            def title
              t('.title')
                ^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BookComponent < ViewComponent::Base
            def title
              t('book_component.title')
            end
          end
        RUBY
      end

      it '明示的なキーを使用している場合は警告されない' do
        expect_no_offenses(<<~RUBY, 'app/components/book_component.rb')
          class BookComponent < ViewComponent::Base
            def title
              t('book_component.title')
            end
          end
        RUBY
      end

      it 'ネストしたコンポーネントでも正しく動作する' do
        expect_offense(<<~RUBY, 'app/components/admin/user_card_component.rb')
          class Admin::UserCardComponent < ViewComponent::Base
            def header
              t('.header')
                ^^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Admin::UserCardComponent < ViewComponent::Base
            def header
              t('admin.user_card_component.header')
            end
          end
        RUBY
      end

      it 'module で囲んだコンポーネントは名前空間を含むキーに修正する' do
        expect_offense(<<~RUBY, 'app/components/admin/book_component.rb')
          module Admin
            class BookComponent < ViewComponent::Base
              def title
                t('.title')
                  ^^^^^^^^ Use explicit key for better maintainability.
              end
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          module Admin
            class BookComponent < ViewComponent::Base
              def title
                t('admin.book_component.title')
              end
            end
          end
        RUBY
      end

      it 'キーがメソッド名に依存しないためプライベートメソッド内でも自動修正する' do
        expect_offense(<<~RUBY, 'app/components/book_component.rb')
          class BookComponent < ViewComponent::Base
            private

            def title
              t('.title')
                ^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BookComponent < ViewComponent::Base
            private

            def title
              t('book_component.title')
            end
          end
        RUBY
      end
    end

    context 'コンポーネントのerbテンプレート' do
      it 'lazy lookupを使用している場合は警告される' do
        expect_offense(<<~RUBY, 'app/components/book_component.html.erb')
          t('.title')
            ^^^^^^^^ Use explicit key for better maintainability.
        RUBY

        expect_correction(<<~RUBY)
          t('book_component.title')
        RUBY
      end

      it '明示的なキーを使用している場合は警告されない' do
        expect_no_offenses(<<~RUBY, 'app/components/book_component.html.erb')
          t('book_component.title')
        RUBY
      end

      it 'ネストしたコンポーネントのerbでも正しく動作する' do
        expect_offense(<<~RUBY, 'app/components/admin/user_card_component.html.erb')
          t('.header')
            ^^^^^^^^^ Use explicit key for better maintainability.
        RUBY

        expect_correction(<<~RUBY)
          t('admin.user_card_component.header')
        RUBY
      end

      it 'サイドカーディレクトリ内のテンプレートはコンポーネント名を重複させない' do
        expect_offense(<<~RUBY, 'app/components/admin/book_component/book_component.html.erb')
          t('.title')
            ^^^^^^^^ Use explicit key for better maintainability.
        RUBY

        expect_correction(<<~RUBY)
          t('admin.book_component.title')
        RUBY
      end
    end

    context 'translateメソッド' do
      it 'translateでも警告される' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def index
              @message = translate('.title')
                                   ^^^^^^^^ Use explicit key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BooksController < ApplicationController
            def index
              @message = translate('books.index.title')
            end
          end
        RUBY
      end
    end
  end

  context 'EnforcedStyle: lazy' do
    let(:enforced_style) { 'lazy' }

    context 'コントローラー' do
      it '明示的なキーを使用している場合は警告される' do
        expect_offense(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('books.create.success')
                                               ^^^^^^^^^^^^^^^^^^^^^^ Use lazy lookup key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('.success')
            end
          end
        RUBY
      end

      it 'lazy lookupを使用している場合は警告されない' do
        expect_no_offenses(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            def create
              redirect_to books_url, notice: t('.success')
            end
          end
        RUBY
      end

      it '名前空間付きの明示的なキーも警告される' do
        expect_offense(<<~RUBY, 'app/controllers/admin/books_controller.rb')
          class Admin::BooksController < ApplicationController
            def create
              t('admin.books.create.success')
                ^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Use lazy lookup key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class Admin::BooksController < ApplicationController
            def create
              t('.success')
            end
          end
        RUBY
      end

      it 'プライベートメソッド内の明示的なキーは警告されない' do
        expect_no_offenses(<<~RUBY, 'app/controllers/books_controller.rb')
          class BooksController < ApplicationController
            private

            def helper_method
              t('books.helper_method.success')
            end
          end
        RUBY
      end
    end

    context 'コンポーネント' do
      it '明示的なキーを使用している場合は警告される' do
        expect_offense(<<~RUBY, 'app/components/book_component.rb')
          class BookComponent < ViewComponent::Base
            def title
              t('book_component.title')
                ^^^^^^^^^^^^^^^^^^^^^^ Use lazy lookup key for better maintainability.
            end
          end
        RUBY

        expect_correction(<<~RUBY)
          class BookComponent < ViewComponent::Base
            def title
              t('.title')
            end
          end
        RUBY
      end
    end
  end
end
