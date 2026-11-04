// OpenPak: see OpenPakRedirect.h.
#include "Core/IOS/Network/IP/OpenPakRedirect.h"

#include <algorithm>
#include <cctype>
#include <mutex>
#include <string_view>

#include "Core/Config/MainSettings.h"

namespace Core::OpenPakRedirect
{
namespace
{
std::mutex g_mutex;
std::vector<std::string> g_suffixes = CompiledInSuffixes();
std::vector<std::string> g_never;
std::vector<std::pair<std::string, std::string>> g_overrides;
std::string g_address;  // empty: MAIN_WII_OPENPAK_SERVER applies

std::string Lower(std::string_view text)
{
  std::string out(text);
  std::transform(out.begin(), out.end(), out.begin(),
                 [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
  return out;
}

// Suffix match on already-lowered strings: hostname is under the family when it ends
// with the dotted suffix, or is the family's apex.
bool SuffixMatchLowered(std::string_view hostname, std::string_view suffix)
{
  if (hostname.size() >= suffix.size() &&
      hostname.compare(hostname.size() - suffix.size(), suffix.size(), suffix) == 0)
  {
    return true;
  }
  return !suffix.empty() && suffix[0] == '.' && hostname == suffix.substr(1);
}
}  // namespace

const std::vector<std::string>& CompiledInSuffixes()
{
  static const std::vector<std::string> suffixes = {
      ".nintendowifi.net", ".gamespy.com", ".nintendo.net", ".openpak.org"};
  return suffixes;
}

void SetRedirectSuffixes(std::vector<std::string> suffixes)
{
  std::lock_guard lock(g_mutex);
  g_suffixes = std::move(suffixes);
}

void SetNeverRedirect(std::vector<std::string> hostnames)
{
  std::lock_guard lock(g_mutex);
  g_never = std::move(hostnames);
}

void SetRedirectOverrides(std::vector<std::pair<std::string, std::string>> overrides)
{
  std::lock_guard lock(g_mutex);
  g_overrides = std::move(overrides);
}

void SetServerAddress(std::string address)
{
  std::lock_guard lock(g_mutex);
  g_address = std::move(address);
}

bool RedirectSuffixMatch(const std::string& hostname)
{
  const std::string lowered = Lower(hostname);
  std::lock_guard lock(g_mutex);
  for (const std::string& suffix : g_suffixes)
  {
    if (SuffixMatchLowered(lowered, Lower(suffix)))
      return true;
  }
  return false;
}

std::optional<std::string> Resolve(const std::string& hostname)
{
  const std::string lowered = Lower(hostname);
  std::lock_guard lock(g_mutex);
  for (const std::string& never : g_never)
  {
    if (lowered == Lower(never))
      return std::nullopt;
  }
  for (const auto& [name, address] : g_overrides)
  {
    if (lowered == Lower(name))
      return address;
  }
  for (const std::string& suffix : g_suffixes)
  {
    if (SuffixMatchLowered(lowered, Lower(suffix)))
    {
      if (!g_address.empty())
        return g_address;
      return Config::Get(Config::MAIN_WII_OPENPAK_SERVER);
    }
  }
  return std::nullopt;
}

std::string ServerAddress()
{
  std::lock_guard lock(g_mutex);
  if (!g_address.empty())
    return g_address;
  return Config::Get(Config::MAIN_WII_OPENPAK_SERVER);
}
}  // namespace Core::OpenPakRedirect
