# frozen_string_literal: true

# SPDX-FileCopyrightText: Copyright (c) 2009-2026 Yegor Bugayenko
# SPDX-License-Identifier: MIT

require 'minitest/autorun'
require_relative 'test__helper'
require_relative '../objects/nb'
require_relative '../objects/humans'
require_relative '../objects/telechats'

# Test of Telechats.
# Author:: Yegor Bugayenko (yegor256@gmail.com)
# Copyright:: Copyright (c) 2009-2026 Yegor Bugayenko
# License:: MIT
class Nb::TelechatsTest < Minitest::Test
  def test_adds_and_reads_chat
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    telechats = Nb::Telechats.new(test_pgsql)
    chat = test_chat
    assert_nil(telechats.chat_of(human))
    refute(telechats.exists?(chat))
    assert_nil(telechats.identity_of(chat))
    telechats.add(chat, human)
    assert_equal(chat, telechats.chat_of(human))
    assert(telechats.exists?(chat))
    assert_equal(human.identity, telechats.identity_of(chat))
  end

  def test_updates_existing_chat
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    telechats = Nb::Telechats.new(test_pgsql)
    first = test_chat
    second = test_chat
    telechats.add(first, human)
    telechats.add(second, human)
    assert_equal(second, telechats.chat_of(human))
    refute(telechats.exists?(first))
    assert_nil(telechats.identity_of(first))
    assert(telechats.exists?(second))
    assert_equal(human.identity, telechats.identity_of(second))
  end

  def test_handles_missing_human_and_unknown_chat
    ghost = Nb::Humans.new(test_pgsql).take(test_name)
    telechats = Nb::Telechats.new(test_pgsql)
    chat = test_chat
    assert_nil(telechats.chat_of(ghost))
    refute(telechats.exists?(chat))
    assert_nil(telechats.identity_of(chat))
  end

  def test_separates_chats_for_different_humans
    humans = Nb::Humans.new(test_pgsql)
    alice = humans.take(test_name).create
    bob = humans.take(test_name).create
    telechats = Nb::Telechats.new(test_pgsql)
    first = test_chat
    second = test_chat
    telechats.add(first, alice)
    telechats.add(second, bob)
    assert_equal(first, telechats.chat_of(alice))
    assert_equal(second, telechats.chat_of(bob))
    assert_equal(alice.identity, telechats.identity_of(first))
    assert_equal(bob.identity, telechats.identity_of(second))
  end

  def test_adds_chat_passed_as_numeric_string
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    telechats = Nb::Telechats.new(test_pgsql)
    chat = test_chat
    telechats.add(chat.to_s, human)
    assert_equal(chat, telechats.chat_of(human))
    assert(telechats.exists?(chat))
    assert_equal(human.identity, telechats.identity_of(chat))
  end

  private

  def test_chat
    rand(100_000..99_999_999)
  end
end
