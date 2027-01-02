# frozen_string_literal: true

# SPDX-FileCopyrightText: Copyright (c) 2009-2026 Yegor Bugayenko
# SPDX-License-Identifier: MIT

require 'minitest/autorun'
require 'rack/test'
require 'json'
require 'faraday'
require 'uri'
require_relative 'test__helper'
require_relative '../netbout'
require_relative '../objects/nb'
require_relative '../objects/humans'
require_relative '../objects/telechats'

module Rack
  module Test
    class Session
      def default_env
        { 'REMOTE_ADDR' => '127.0.0.1', 'HTTPS' => 'on' }.merge(headers_for_env)
      end
    end
  end
end

# Test of web front.
# Author:: Yegor Bugayenko (yegor256@gmail.com)
# Copyright:: Copyright (c) 2009-2026 Yegor Bugayenko
# License:: MIT
class Nb::AppTest < Minitest::Test
  include Rack::Test::Methods

  def app
    Sinatra::Application
  end

  def test_renders_pages
    pages = [
      '/version',
      '/robots.txt',
      '/',
      '/logo.svg'
    ]
    pages.each do |p|
      get(p)
      assert_predicate(last_response, :ok?, last_response.body)
    end
  end

  def test_not_found
    ['/unknown_path', '/js/x/y/z/not-found.js', '/css/a/b/c/not-found.css'].each do |p|
      get(p)
      assert_equal(404, last_response.status, last_response.body)
      assert_equal('text/html;charset=utf-8', last_response.content_type)
    end
  end

  def test_200_user_pages
    login
    pages = [
      '/inbox'
    ]
    pages.each do |p|
      get(p)
      assert_equal(200, last_response.status, "#{p} fails: #{last_response.body}")
    end
  end

  def test_create_bout
    login
    post('/start', 'title=hello+world!')
    assert_equal(302, last_response.status, last_response.body)
    id = last_response.headers['X-Netbout-Bout'].to_i
    assert_predicate(id, :positive?)
    get("/bout/#{id}")
    assert_equal(200, last_response.status, last_response.body)
    json = JSON.parse(last_response.body)
    assert_equal(id, json['id'])
    get("/b/#{id}")
    assert_equal(302, last_response.status, last_response.body)
    assert_equal(last_response.headers['X-Netbout-Bout'].to_i, id)
  end

  def test_tag_bout
    login
    post('/start', 'title=hello+world!')
    assert_equal(302, last_response.status, last_response.body)
    id = last_response.headers['X-Netbout-Bout'].to_i
    assert_predicate(id, :positive?)
    get("/tags/#{id}")
    assert_equal(200, last_response.status, last_response.body)
    json = JSON.parse(last_response.body)
    assert_equal(0, json.size)
  end

  def test_post_message
    login
    post('/start', 'title=hello+world!')
    assert_equal(302, last_response.status, last_response.body)
    id = last_response.headers['X-Netbout-Bout'].to_i
    assert_predicate(id, :positive?)
    post("/b/#{id}/post", 'text=how+are+you')
    assert_equal(302, last_response.status, last_response.body)
    msg = last_response.headers['X-Netbout-Message'].to_i
    assert_predicate(msg, :positive?)
    get("/message/#{msg}")
    assert_equal(200, last_response.status, last_response.body)
    json = JSON.parse(last_response.body)
    assert_equal(msg, json['id'])
    get('/search')
    assert_equal(200, last_response.status, last_response.body)
    json = JSON.parse(last_response.body)
    assert_equal(msg, json[0]['id'])
  end

  def test_flag_message
    login
    post('/start', 'title=hello+world!')
    assert_equal(302, last_response.status, last_response.body)
    id = last_response.headers['X-Netbout-Bout'].to_i
    assert_predicate(id, :positive?)
    post("/b/#{id}/post", 'text=how+are+you')
    assert_equal(302, last_response.status, last_response.body)
    msg = last_response.headers['X-Netbout-Message'].to_i
    assert_predicate(msg, :positive?)
    name = 'some-flag'
    post("/m/#{msg}/attach", "name=#{name}")
    assert_equal(302, last_response.status, last_response.body)
    get("/message/#{msg}")
    assert_equal(200, last_response.status, last_response.body)
    json = JSON.parse(last_response.body)
    assert_equal(name, json['flags'][0]['name'])
    get("/flags/#{msg}")
    assert_equal(200, last_response.status, last_response.body)
    assert_equal(1, JSON.parse(last_response.body).size)
  end

  def test_github_callback
    get('/github-callback?code=99999')
    assert_equal(302, last_response.status, last_response.body)
  end

  def test_login_via_token
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    token = human.tokens.get
    header('X-Netbout-Token', token)
    post('/start', 'title=hello+world!')
    assert_equal(302, last_response.status, last_response.body)
    refute_nil(last_response.headers['X-Netbout-Bout'])
  end

  def test_telegram_linking_when_disabled
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    login(human.identity)
    get('/telegram?id=123')
    assert_equal(302, last_response.status, last_response.body)
    assert_equal('Your account linked with Telegram chat #123, thanks!', last_response.headers['X-Netbout-Flash'])
    telechats = Nb::Telechats.new(test_pgsql)
    assert_equal(123, telechats.chat_of(human))
    assert_equal(human.identity, telechats.identity_of(123))
  end

  def test_telegram_linking_when_enabled
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    login(human.identity)
    chat = test_chat
    requests = []
    with_telegram_stub(requests, chat) do
      get("/telegram?id=#{chat}")
    end
    assert_equal(302, last_response.status, last_response.body)
    assert_equal("Your account linked with Telegram chat ##{chat}, thanks!", last_response.headers['X-Netbout-Flash'])
    assert_equal(chat, Nb::Telechats.new(test_pgsql).chat_of(human))
    assert_equal(1, requests.size)
    assert_equal('/bottest-token/sendMessage', requests.first[:path])
    assert_equal(chat.to_s, requests.first[:params]['chat_id'])
    assert_equal('Markdown', requests.first[:params]['parse_mode'])
    assert_equal('true', requests.first[:params]['disable_web_page_preview'])
    expected = "We identified you as [@#{human.identity}](https://netbout.com/u/#{human.identity}), thanks!"
    assert_equal(expected, requests.first[:params]['text'])
  end

  def test_telegram_relinking_updates_chat
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    login(human.identity)
    first = test_chat
    second = test_chat
    get("/telegram?id=#{first}")
    assert_equal(302, last_response.status, last_response.body)
    get("/telegram?id=#{second}")
    assert_equal(302, last_response.status, last_response.body)
    assert_equal("Your account linked with Telegram chat ##{second}, thanks!", last_response.headers['X-Netbout-Flash'])
    telechats = Nb::Telechats.new(test_pgsql)
    assert_equal(second, telechats.chat_of(human))
    refute(telechats.exists?(first))
    assert_equal(human.identity, telechats.identity_of(second))
  end

  def test_telegram_linking_via_token
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    header('X-Netbout-Token', human.tokens.get)
    chat = test_chat
    get("/telegram?id=#{chat}")
    assert_equal(302, last_response.status, last_response.body)
    assert_equal("Your account linked with Telegram chat ##{chat}, thanks!", last_response.headers['X-Netbout-Flash'])
    assert_equal(chat, Nb::Telechats.new(test_pgsql).chat_of(human))
  end

  def test_telegram_requires_login
    get("/telegram?id=#{test_chat}")
    assert_equal(302, last_response.status, last_response.body)
    assert_equal('You have to login first', last_response.headers['X-Netbout-Flash'])
  end

  def test_telegram_rejects_invalid_chat_id
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    login(human.identity)
    ['/telegram', '/telegram?id=', '/telegram?id=0', '/telegram?id=abc', '/telegram?id=123abc'].each do |path|
      get(path)
      assert_equal(302, last_response.status, "#{path}: #{last_response.body}")
      assert_equal('Invalid Telegram chat ID', last_response.headers['X-Netbout-Flash'], path)
    end
    assert_nil(Nb::Telechats.new(test_pgsql).chat_of(human))
  end

  def test_telepost_skips_when_chat_is_nil
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    requests = []
    with_telegram_stub(requests, test_chat) do
      app = Sinatra::Application.new!
      app.instance_variable_set(:@locals, { human: human })
      app.send(:telepost, 'hello')
    end
    assert_empty(requests)
  end

  private

  def test_chat
    rand(200_000_000..999_999_999)
  end

  def with_telegram_stub(requests, chat)
    config = Sinatra::Application.settings.config
    previous_config = config['telegram']
    original_new = Faraday.method(:new)
    stubs = Faraday::Adapter::Test::Stubs.new do |stub|
      stub.post('/bottest-token/sendMessage') do |env|
        requests << { path: env.url.path, params: URI.decode_www_form(env.body).to_h }
        body = JSON.generate(
          ok: true,
          result: {
            message_id: 1,
            date: 1_700_000_000,
            text: 'ok',
            chat: { id: chat }
          }
        )
        [200, { 'Content-Type' => 'application/json' }, body]
      end
    end
    builder = proc do |f|
      f.request :multipart
      f.request :url_encoded
      f.response :json, content_type: /\bjson$/
      f.adapter :test, stubs
    end
    Faraday.define_singleton_method(:new) do |url = nil, options = nil|
      if options
        original_new.call(url, options, &builder)
      else
        original_new.call(url, &builder)
      end
    end
    config['telegram'] = { 'token' => 'test-token' }
    yield
  ensure
    config['telegram'] = previous_config
    Faraday.define_singleton_method(:new, original_new)
  end

  def login(name = test_name)
    enc = GLogin::Cookie::Open.new(
      { 'id' => name, 'login' => name },
      ''
    ).to_s
    set_cookie("identity=#{enc}")
  end
end
