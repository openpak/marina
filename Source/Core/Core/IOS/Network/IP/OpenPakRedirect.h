// OpenPak: the applied network profile (emulators/prds/emulator-network-profile-prd.md §4c).
// At launch the fetched profile replaces the compiled-in suffix list and, when it carries
// one, the server address; until then the compiled-in list and MAIN_WII_OPENPAK_SERVER
// apply. This holder is the seam between the profile fetched in the Qt layer and the
// resolver inside IOS, which never blocks a game on the network.
//
// Precedence for one hostname (mirroring openpak::NetworkProfile::RedirectFor):
// a `never` name is left alone, an override wins its own address, then the suffixes
// (a family covers its apex and everything below it) resolve to the server address.
#pragma once

#include <optional>
#include <string>
#include <utility>
#include <vector>

namespace Core::OpenPakRedirect
{
// The compiled-in fallback: what the Wii family redirects until a fetched or cached
// profile replaces it. Mirrors openpak::NetworkProfile::BuiltIn("wii").
const std::vector<std::string>& CompiledInSuffixes();

// Replaces the compiled-in suffix list. Exact names belong here too: a full hostname
// matches only itself as a suffix pattern, which is exactly the semantics it needs.
void SetRedirectSuffixes(std::vector<std::string> suffixes);

// Exact names that must reach the real internet even under a matching suffix.
void SetNeverRedirect(std::vector<std::string> hostnames);

// Exact names with an address of their own, ahead of the suffixes.
void SetRedirectOverrides(std::vector<std::pair<std::string, std::string>> overrides);

// Overrides MAIN_WII_OPENPAK_SERVER while set. The setting stays the fallback.
void SetServerAddress(std::string address);

// Whether hostname is under one of the applied suffixes (compiled-in until replaced).
// Case-insensitive; a family covers its apex ("nintendowifi.net" is in
// ".nintendowifi.net") but never a name that merely ends with the same letters.
bool RedirectSuffixMatch(const std::string& hostname);

// The full precedence: the address hostname resolves to, or nothing when the name
// is not OpenPak's to answer (a `never` name or no match).
std::optional<std::string> Resolve(const std::string& hostname);

// The address a redirected name resolves to: the applied profile's address when one is
// applied, else MAIN_WII_OPENPAK_SERVER.
std::string ServerAddress();
}  // namespace Core::OpenPakRedirect
