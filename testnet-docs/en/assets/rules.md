---
title: Asset Config Rules
description: Guide on Asset Configuration, Smart Rules, Root Domain Suffixes, Custom Fields, and History Cleanup
---

# Asset Config Rules

TestNet provides a rich set of system dictionaries, automation policies, and cleanup rules under the **"Asset Management" -> "Asset Config"** sub-menu, helping security teams automate asset tagging, access control filtering, multi-dimensional attribute customization, and data lifecycle management.

---

![Asset config — tags & auto-tagging rules](/screenshots/asset-config-tag.png)

## 1. Asset Smart Rules (AUTO_TAG / ACCESS_RULE / OWNERSHIP)

Asset rules trigger automatically when assets are saved (including scan tool reporting and manual imports) to implement automated list filtering, asset tagging, and ownership assignment.

> [!NOTE]
> In addition to the three asset smart rules listed below, asset configuration also includes **TAG** (tag dictionary management), **NOTIFICATION** (notification trigger rules), and **HISTORY_CLEANUP** (history cleanup config) types. See respective sections below for details.

### Rule Configuration Types (Config Type)

| Rule Type (Config Type) | Target Effect | Effect Description |
|-----------------------|-------------------|----------|
| **ACCESS_RULE (Access Control Rule)** | **BLACKLIST** / **WHITELIST** | Pre-save asset filtering. If an asset hits the blacklist or misses an enabled whitelist, it will be directly blocked and not saved to the database. |
| **AUTO_TAG (Auto-Tagging)** | **Applied Tag List** (Tags, comma-separated) | Automatically applies specified tags to assets matching the rule characteristics. The tags used must already exist in the system tag dictionary, otherwise they will be automatically ignored. |
| **OWNERSHIP (Ownership Mapping Rule)** | **Owner** / **Department** / **CompanyId** | Automatically sets the data ownership entity and responsible owner for assets. Note: ownership rules cannot move an asset into a different project; project membership is decided by the context at entry time. |
| **NOTIFICATION (Notification Trigger Rule)** | **Channel + Recipients** | When asset events (e.g., new asset saved, new vulnerability found) occur, automatically sends notifications via configured channels. See [Notification Center](/en/notification/overview). |

### Match Fields and Match Algorithms

The system matches data by configuring specific match fields and algorithms for rules, without needing to write complex code logic:

#### Match Field (Config Key)
- Specifies which field of the asset entity to match. Examples: `subDomain`, `ip`, `url`, `title`, `service`, `product`, etc.
- Supports comma-separated **multi-field matching (OR relation)**. For example, if `config_key` is `url,subDomain`, as long as any one of these field values matches the rule value, the match is triggered.
- **If left empty**: The system will automatically attempt matching against **all core fields** of the asset type (e.g. for IP type: `ip`, `isp`, `country`, `province`, etc.).

#### Match Algorithm (Matcher Type)
Rules support the following 7 match algorithms when comparing field values:

| Match Type (Matcher Type) | Logic | Sample Match Value (Matcher Value) |
|------------------------|----------|----------------------------|
| **EXACT** | Exact equality match (case-insensitive) | `dev-api` |
| **PREFIX** | Prefix match | `dev-` |
| **SUFFIX** / **DOMAIN_SUFFIX** | Suffix/domain suffix match (automatically adapts leading `.`) | `.gov.cn` / `baidu.com` |
| **CONTAINS** | Contains substring match | `staging` |
| **REGEX** | Regular expression matching | `^test-[0-9]+\.domain\.com$` |
| **CIDR** | CIDR network range validation (only used for IP asset related field matching) | `192.168.1.0/24` / `10.0.0.0/8` |

### Rule Configuration Best Practices

#### Block Internal/Private Assets from Being Saved
To prevent non-compliant internal IP addresses from being automatically saved to the system, configure a blacklist block:
- **Rule Type**: `ACCESS_RULE` (BLACKLIST) | **Config Key**: `ip` | **Matcher Type**: `CIDR` | **Matcher Value**: `10.0.0.0/8` (or `192.168.0.0/16`)

#### Auto-Tag High-Risk Ports
- **Rule Type**: `AUTO_TAG` | **Config Key**: `port` | **Matcher Type**: `REGEX` | **Matcher Value**: `^(22|3389|3306|6379|27017)$` | **Assigned Tags**: `High-Risk Exposed Port`

#### Auto-Assign Asset Owner
- **Rule Type**: `OWNERSHIP` | **Config Key**: `subDomain` | **Matcher Type**: `PREFIX` | **Matcher Value**: `dev-` | **Effect Parameters**: Configure Owner as `dev-team` and assign to a specific project.

---

## 2. Root Domain Suffixes

### Function Background
When a distributed client discovers new subdomains (e.g., `mail.example.com.cn`) and reports them, the system needs to automatically extract their **Primary Domain** (e.g., `example.com.cn`).
Stripping only the last segment can incorrectly resolve the domain as `com.cn`.

### Configuration Effect
The system uses the global **Root Domain Suffix Dictionary** for splitting:
- Admins configure and enable various domain suffixes (e.g., `com.cn`, `edu.cn`, `net.cn`, `gov.cn`) in the **"Root Domain"** configuration;
- The backend automatically queries active (`ACTIVE`) suffixes to guarantee the accuracy of parent domain extraction.

### 3. Parent Domain Linkage Resolution Priority (SubDomainLinkageHandler)
When registering a new subdomain (manually or via scanning tasks), the system applies a two-tier progressive strategy to deduce its parent domain:
1. **Longest Registered Suffix Match First**: The handler inspects existing `Domain` assets within the current project. If the subdomain matches the suffix of an already-registered domain (e.g. `guitest-a.example.com` exists in the project and `api.guitest-a.example.com` is reported), it links directly to that registered domain instead of falling back to a shorter root domain (`example.com`);
2. **Root Domain Suffix Fallback**: If no registered domain matches, the system splits the hostname using active entries in the Root Domain Suffix Dictionary, creates the root domain idempotently, and links the subdomain.

---

![Custom attribute fields management](/screenshots/asset-config-customfield.png)

## 3. Custom Fields

### Function Background
Beyond system-defined fields, organizations often need to extend asset schemas with custom metadata (e.g., mapping a subdomain's "business line importance" or tagging an IP's "security level").

### Supported Field Types
In the **"Custom Fields"** view, users can declare custom attributes for any of the 8 core assets:
- **INPUT**: Single-line text input;
- **TEXT / URL**: Multi-line textbox, ideal for notes or external links;
- **NUMBER**: Numeric input with min/max validation;
- **SELECT / MULTI_SELECT**: Dropdown selection menu. Options must be structured as a valid JSON array, e.g.: `[{"label": "High", "value": "high"}, {"label": "Normal", "value": "normal"}]`;
- **DATE**: Date/time selector (precise to seconds);
- **CHECKBOX**: Boolean toggles/switches.

### Integration Behavior
* **Dynamic Form Rendering**: Once a custom field definition is saved and active (`ACTIVE`), edit modals for the corresponding asset dynamically append fields at the bottom.
* **List Views**: Custom fields are displayed in the asset list and detail views, supporting sorting and advanced filtering.

---

## 4. History Cleanup

### Function Background
Frequent scanning creates large volumes of asset change logs. To prevent historical data from consuming excessive storage, Admins can manage log lifecycles.

### Parameters
Control retention via **"History Cleanup"**:
- **Enabled (enabled)**: When active, the system automatically cleans up periodically;
- **Retention Days (retentionDays)**: Maximum logs retention (default: `90` days; older records are automatically cleaned up);
- **Cleanup Hour (cleanupHour)**: Scheduled hour for the task (defaults to `3` AM daily).

---

## 5. Vulnerability Categories

### Function Background
To standardize scan reports and ensure remediation recommendations are consistent across different PoC findings, TestNet provides a central vulnerability classification dictionary.

### Usage
Under **"Vulnerability Config"**:
- Admins add common categories (e.g., `SQL Injection`, `XSS`, `Unauthorized Access`);
- Pre-populate detailed **Remediation Recommendations (notes)**;
- When matching vulnerabilities are recorded, the default recommendations are automatically filled, reducing administrative overhead during reporting.

---

## 6. Notes

1. **Trigger Timing**: Asset configuration rules (`ACCESS_RULE`, `AUTO_TAG`, `OWNERSHIP`) **re-run on every save/update** (including manual edits and merge-updates from repeated scan reports), so rule changes take effect on existing data immediately.
2. **Rule Priority**: `ACCESS_RULE` (Blacklist/Whitelist blocks) holds the highest priority. If a save is blocked (`BLOCK`), subsequent auto-tagging or ownership assignments are aborted.
3. **Tag Dependencies**: Tags specified in tagging rules must first exist and be active in **"Tag Management"**, otherwise they will be ignored during matching.
