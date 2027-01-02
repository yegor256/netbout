# frozen_string_literal: true

# SPDX-FileCopyrightText: Copyright (c) 2009-2026 Yegor Bugayenko
# SPDX-License-Identifier: MIT

require 'minitest/autorun'
require_relative 'test__helper'
require_relative '../objects/nb'
require_relative '../objects/humans'
require_relative '../objects/bouts'
require_relative '../objects/messages'

# Test of Messages.
# Author:: Yegor Bugayenko (yegor256@gmail.com)
# Copyright:: Copyright (c) 2009-2026 Yegor Bugayenko
# License:: MIT
class Nb::MessagesTest < Minitest::Test
  def test_posts_and_takes
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    bouts = human.bouts
    bout = bouts.start('hi')
    m1 = bout.post('Hey, you!')
    m2 = human.messages.take(m1.id)
    assert_predicate(m2, :exists?)
  end

  def test_rejects_missing_message
    human = Nb::Humans.new(test_pgsql).take(test_name).create
    assert_raises(Nb::Messages::MessageNotFound) { human.messages.take(0) }
  end
end
