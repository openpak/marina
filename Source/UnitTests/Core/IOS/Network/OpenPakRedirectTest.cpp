// SPDX-FileCopyrightText: Copyright 2026 OpenPak
// SPDX-License-Identifier: GPL-2.0-or-later

#include <algorithm>
#include <string>
#include <vector>

#include <gtest/gtest.h>

#include "Core/IOS/Network/IP/OpenPakRedirect.h"

// The compiled-in fallback must redirect the Wii families with no profile
// fetched (offline first boot). Runs before any test that mutates the holder.
TEST(OpenPakRedirect, CompiledInFallbackMatchesWiiHosts)
{
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("nas.nintendowifi.net"));
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("gamestats2.gs.nintendowifi.net"));
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("peerchat.gamespy.com"));
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("sandbox.nintendo.net"));
  // A family covers its apex too, as openpak::NetworkProfile::NameInFamilies does.
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("nintendowifi.net"));
  // ...but never a name that merely ends with the same letters.
  EXPECT_FALSE(Core::OpenPakRedirect::RedirectSuffixMatch("example.com"));
  EXPECT_FALSE(Core::OpenPakRedirect::RedirectSuffixMatch("evilnintendowifi.net"));
  EXPECT_FALSE(Core::OpenPakRedirect::RedirectSuffixMatch("nintendowifi.net.evil.example"));
}

// A fetched profile replaces the fallback wholesale: only its own names match.
TEST(OpenPakRedirect, AppliedProfileReplacesFallback)
{
  Core::OpenPakRedirect::SetRedirectSuffixes({".example.org"});
  EXPECT_TRUE(Core::OpenPakRedirect::RedirectSuffixMatch("a.example.org"));
  EXPECT_FALSE(Core::OpenPakRedirect::RedirectSuffixMatch("nas.nintendowifi.net"));
  Core::OpenPakRedirect::SetRedirectSuffixes({});
  EXPECT_FALSE(Core::OpenPakRedirect::RedirectSuffixMatch("a.example.org"));
}

// The compiled-in list is the Wii families, mirroring
// openpak::NetworkProfile::BuiltIn("wii").
TEST(OpenPakRedirect, CompiledInListCoversWiiFamilies)
{
  const std::vector<std::string>& list = Core::OpenPakRedirect::CompiledInSuffixes();
  for (const char* family :
       {".nintendowifi.net", ".gamespy.com", ".nintendo.net", ".openpak.org"})
  {
    EXPECT_NE(std::find(list.begin(), list.end(), family), list.end()) << family;
  }
}

// Full precedence, as openpak::NetworkProfile::RedirectFor defines it:
// a `never` name is left alone, an override wins its own address, then the
// suffixes resolve to the server address. Restores the compiled-in state.
TEST(OpenPakRedirect, PrecedenceNeverOverrideSuffix)
{
  Core::OpenPakRedirect::SetRedirectSuffixes({".nintendowifi.net"});
  Core::OpenPakRedirect::SetNeverRedirect({"conntest.nintendowifi.net"});
  Core::OpenPakRedirect::SetRedirectOverrides({{"special.nintendowifi.net", "203.0.113.7"}});

  EXPECT_FALSE(Core::OpenPakRedirect::Resolve("conntest.nintendowifi.net").has_value());

  const auto special = Core::OpenPakRedirect::Resolve("special.nintendowifi.net");
  ASSERT_TRUE(special.has_value());
  EXPECT_EQ(*special, "203.0.113.7");

  const auto plain = Core::OpenPakRedirect::Resolve("nas.nintendowifi.net");
  ASSERT_TRUE(plain.has_value());
  EXPECT_EQ(*plain, Core::OpenPakRedirect::ServerAddress());

  EXPECT_FALSE(Core::OpenPakRedirect::Resolve("example.com").has_value());
  EXPECT_TRUE(Core::OpenPakRedirect::Resolve("NAS.NINTENDOWIFI.NET").has_value());

  Core::OpenPakRedirect::SetRedirectSuffixes(Core::OpenPakRedirect::CompiledInSuffixes());
  Core::OpenPakRedirect::SetNeverRedirect({});
  Core::OpenPakRedirect::SetRedirectOverrides({});
}
