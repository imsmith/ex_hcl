# Working with HCL in Elixir

HCL is the configuration language underneath every HashiCorp tool — Terraform,
Vault, Consul, Nomad, Packer, Boundary, Waypoint. If you operate
infrastructure, you have HCL files. Probably a lot of them.

ExHcl makes those files native Elixir data. Parse them, query them, transform
them, write them back. No regex. No string templates. No shelling out to
`terraform` or `hcl2json`.

This guide walks through real examples from simple to complex, covering
patterns you'll encounter across the HashiCorp portfolio.

## Getting started

```elixir
Mix.install([{:ex_hcl, path: "/path/to/ex_hcl"}])
```

Or in `mix.exs`:

```elixir
{:ex_hcl, "~> 0.1.0"}
```

The two operations you'll use most:

```elixir
# Parse: text -> document tree (preserves everything)
{:ok, doc} = ExHcl.parse(hcl_text)

# Decode: text -> plain maps (evaluates expressions)
{:ok, map} = ExHcl.decode(hcl_text)
```

Use `parse` when you need to modify and write back. Use `decode` when you
just need the values.

### Types

ExHcl targets Elixir 1.20 and compiles with warnings as errors, so the
compiler's type inference checks the library on every build. The structs you
pattern match on are typed against two shared unions: `t:ExHcl.body_node/0`
(`Attr`, `Block`, `Comment`) and `t:ExHcl.expr/0` (every expression node plus
the scalars, lists, and maps a decoded value can produce). Function
signatures in the docs are `@spec` declarations; the checker infers its own
types and does not read them, but they are the contract to code against.

## Terraform: the basics

Most HCL you'll encounter is Terraform. Start with a simple provider and
resource:

```elixir
hcl = """
provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "logs" {
  bucket = "my-app-logs-2026"

  tags = {
    Environment = "production"
    Team        = "platform"
  }
}
"""

{:ok, map} = ExHcl.decode(hcl)
```

The decoded map nests blocks by type and labels:

```elixir
map["provider"]["aws"]["region"]
#=> "us-east-1"

map["resource"]["aws_s3_bucket"]["logs"]["bucket"]
#=> "my-app-logs-2026"

map["resource"]["aws_s3_bucket"]["logs"]["tags"]
#=> %{"Environment" => %ExHcl.Literal{value: "production", ...}, ...}
```

### Reading values from parsed documents

When you need to preserve the document for round-trip editing, use `parse`
and navigate with `get_in`:

```elixir
{:ok, doc} = ExHcl.parse(hcl)

# get_in walks through block types and labels
bucket = get_in(doc, ["resource", "aws_s3_bucket", "logs", "bucket"])
bucket.value
#=> "my-app-logs-2026"
```

### Modifying values

```elixir
updated = put_in(doc,
  ["resource", "aws_s3_bucket", "logs", "bucket"],
  %ExHcl.Literal{value: "my-app-logs-2027", raw: ~s("my-app-logs-2027")})

{:ok, text} = ExHcl.encode(updated)
# The bucket name changed. Everything else — comments, formatting, tags — untouched.
```

## Terraform: multiple resources and bulk transforms

Real Terraform has dozens of resources. ExHcl's `walk` function visits every
node in the tree:

```elixir
hcl = """
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.micro"
  count         = 3

  tags = {
    Name = "web"
    Env  = "prod"
  }
}

resource "aws_instance" "api" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.small"
  count         = 2

  tags = {
    Name = "api"
    Env  = "prod"
  }
}

resource "aws_instance" "worker" {
  ami           = "ami-0c55b159cbfafe1f0"
  instance_type = "t3.medium"

  tags = {
    Name = "worker"
    Env  = "prod"
  }
}
"""

{:ok, doc} = ExHcl.parse(hcl)
```

### Migrate instance types across all resources

```elixir
migrated = ExHcl.walk(doc, fn
  %ExHcl.Attr{name: "instance_type", expr: %ExHcl.Literal{value: type} = lit} = attr
  when is_binary(type) ->
    new_type = String.replace(type, "t3.", "t3a.")
    %{attr | expr: %{lit | value: new_type, raw: ~s("#{new_type}")}}

  node -> node
end)

{:ok, text} = ExHcl.encode(migrated)
# Every t3.* is now t3a.* — ARM-based, 10% cheaper.
```

### Audit all resources

Use `Enumerable` to scan the document:

```elixir
{:ok, decoded} = ExHcl.decode(hcl)

for {type, instances} <- decoded["resource"],
    {name, attrs} <- instances do
  %{
    resource: "#{type}.#{name}",
    instance_type: attrs["instance_type"],
    count: attrs["count"] || 1
  }
end
```

### Add a tag to every resource

```elixir
tagged = ExHcl.walk(doc, fn
  %ExHcl.Attr{name: "tags", expr: %ExHcl.Literal{value: tags} = lit} = attr
  when is_map(tags) ->
    new_tags = Map.put(tags, "ManagedBy",
      %ExHcl.Literal{value: "terraform", raw: ~s("terraform")})
    %{attr | expr: %{lit | value: new_tags}}

  node -> node
end)
```

## Terraform: expressions and variables

HCL has a full expression language. ExHcl parses all of it:

```elixir
hcl = """
variable "environment" {
  type    = string
  default = "staging"
}

variable "instance_count" {
  type    = number
  default = 2
}

resource "aws_instance" "app" {
  count         = var.instance_count
  instance_type = var.environment == "production" ? "t3.large" : "t3.micro"
  ami           = "ami-0c55b159cbfafe1f0"

  tags = {
    Name = "app-${var.environment}-${count.index}"
  }
}
"""

{:ok, doc} = ExHcl.parse(hcl)
```

Without variables, expressions stay as `%ExHcl.Unevaluated{}`:

```elixir
{:ok, map} = ExHcl.decode(hcl)
map["resource"]["aws_instance"]["app"]["count"]
#=> %ExHcl.Unevaluated{source: "var.instance_count", ...}
```

Pass variables to evaluate them:

```elixir
{:ok, map} = ExHcl.decode(hcl, vars: %{
  "var" => %{
    "environment" => "production",
    "instance_count" => 5
  },
  "count" => %{"index" => 0}
})

map["resource"]["aws_instance"]["app"]["count"]
#=> 5

map["resource"]["aws_instance"]["app"]["instance_type"]
#=> "t3.large"
```

### For expressions

Terraform uses `for` expressions heavily:

```elixir
hcl = """
variable "users" {
  default = ["alice", "bob", "carol"]
}

resource "aws_iam_user" "team" {
  for_each = toset(var.users)
  name     = each.value
}

output "user_arns" {
  value = [for u in var.users : "arn:aws:iam::user/${u}"]
}
"""
```

### Functions

ExHcl ships with the standard HCL built-in functions. Start the registry
and they're available during decode:

```elixir
ExHcl.Functions.start_link([])

hcl = ~s(upper_name = upper("hello"))
{:ok, map} = ExHcl.decode(hcl)
map["upper_name"]
#=> "HELLO"
```

Register custom functions for your domain:

```elixir
ExHcl.Functions.register("env", {&System.get_env/1, 1})
```

## Vault: secrets engine configuration

Vault uses HCL for policy and configuration:

```elixir
hcl = """
# Database secrets engine configuration
path "database/creds/readonly" {
  capabilities = ["read"]
}

path "database/creds/readwrite" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "secret/data/{{identity.entity.aliases.auth_userpass_*.name}}/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "sys/policies/acl/*" {
  capabilities = ["deny"]
}
"""

{:ok, doc} = ExHcl.parse(hcl)
{:ok, decoded} = ExHcl.decode(hcl)
```

### Audit Vault policies

Find every path that grants write access:

```elixir
write_caps = ["create", "update", "delete"]

writable_paths =
  Enum.flat_map(doc, fn
    %ExHcl.Block{type: "path", labels: [path], body: body} ->
      caps = Enum.find_value(body, [], fn
        %ExHcl.Attr{name: "capabilities", expr: %ExHcl.Literal{value: v}} -> v
        _ -> nil
      end)

      cap_values = Enum.map(caps, fn
        %ExHcl.Literal{value: v} -> v
        v -> v
      end)

      if Enum.any?(cap_values, &(&1 in write_caps)) do
        [{path, cap_values}]
      else
        []
      end

    _ -> []
  end)

# [{"database/creds/readwrite", ["create", "read", "update", "delete", "list"]},
#  {"secret/data/{{identity...}}/*", ["create", "read", "update", "delete", "list"]}]
```

### Generate Vault policies from a template

```elixir
policy = """
path "secret/data/{{team}}/*" {
  capabilities = ["read"]
}

path "secret/data/{{team}}/admin" {
  capabilities = ["create", "read", "update", "delete"]
}
"""

{:ok, doc} = ExHcl.parse(policy)
{template, variables} = ExHcl.to_template(doc)

# Generate policies for each team
for team <- ["platform", "frontend", "data"] do
  {:ok, filled} = ExHcl.fill_template(template,
    Map.new(variables, fn {path, _} ->
      var_name = Enum.join(path, "_")
      {var_name, team}
    end))
  {:ok, text} = ExHcl.encode(filled)
  {team, text}
end
```

## Consul: service mesh configuration

Consul service definitions in HCL:

```elixir
hcl = """
service {
  name = "web"
  port = 8080

  tags = ["v1", "production"]

  check {
    http     = "http://localhost:8080/health"
    interval = "10s"
    timeout  = "2s"
  }

  connect {
    sidecar_service {
      proxy {
        upstreams {
          destination_name = "api"
          local_bind_port  = 9191
        }

        upstreams {
          destination_name = "cache"
          local_bind_port  = 9192
        }
      }
    }
  }
}
"""

{:ok, doc} = ExHcl.parse(hcl)
{:ok, decoded} = ExHcl.decode(hcl)
```

### Map service dependencies

```elixir
# Extract upstream dependencies from the service mesh config
upstreams =
  ExHcl.walk(doc, fn node -> node end)
  # Walk doesn't collect, but we can use it with Enum on decoded data:

{:ok, decoded} = ExHcl.decode(hcl)

service_name = decoded["service"]["name"]
connect = decoded["service"]["connect"]

# Navigate the nested structure
IO.puts("Service: #{service_name}")
IO.puts("Port: #{decoded["service"]["port"]}")
IO.puts("Health check: #{decoded["service"]["check"]["http"]}")
```

## Nomad: job specifications

Nomad jobs are deeply nested HCL — groups, tasks, resources, templates:

```elixir
hcl = """
job "webapp" {
  datacenters = ["dc1", "dc2"]
  type        = "service"

  # Web frontend
  group "web" {
    count = 3

    network {
      port "http" {
        static = 8080
      }
    }

    task "nginx" {
      driver = "docker"

      config {
        image = "nginx:1.25"
        ports = ["http"]
      }

      resources {
        cpu    = 500
        memory = 256
      }

      template {
        data        = "server { listen {{ env \\"NOMAD_PORT_http\\" }}; }"
        destination = "local/nginx.conf"
      }
    }
  }

  # API backend
  group "api" {
    count = 2

    task "api" {
      driver = "docker"

      config {
        image = "myapp/api:latest"
      }

      resources {
        cpu    = 1000
        memory = 512
      }

      env = {
        DB_HOST = "postgres.service.consul"
        DB_PORT = "5432"
      }
    }
  }
}
"""

{:ok, doc} = ExHcl.parse(hcl)
{:ok, decoded} = ExHcl.decode(hcl)
```

### Audit resource allocations

```elixir
# Find every task's resource allocation across all groups
Enum.flat_map(doc, fn
  %ExHcl.Block{type: "job", labels: [job_name], body: job_body} ->
    Enum.flat_map(job_body, fn
      %ExHcl.Block{type: "group", labels: [group_name], body: group_body} ->
        count = Enum.find_value(group_body, 1, fn
          %ExHcl.Attr{name: "count", expr: %ExHcl.Literal{value: c}} -> c
          _ -> nil
        end)

        Enum.flat_map(group_body, fn
          %ExHcl.Block{type: "task", labels: [task_name], body: task_body} ->
            resources = Enum.find_value(task_body, %{}, fn
              %ExHcl.Block{type: "resources", body: res_body} ->
                Map.new(res_body, fn
                  %ExHcl.Attr{name: k, expr: %ExHcl.Literal{value: v}} -> {k, v}
                  _ -> {"?", 0}
                end)
              _ -> nil
            end)

            [%{
              job: job_name,
              group: group_name,
              task: task_name,
              count: count,
              cpu: resources["cpu"] || 0,
              memory: resources["memory"] || 0,
              total_cpu: (resources["cpu"] || 0) * count,
              total_memory: (resources["memory"] || 0) * count
            }]

          _ -> []
        end)

      _ -> []
    end)

  _ -> []
end)

# [%{job: "webapp", group: "web", task: "nginx", count: 3,
#    cpu: 500, memory: 256, total_cpu: 1500, total_memory: 768},
#  %{job: "webapp", group: "api", task: "api", count: 2,
#    cpu: 1000, memory: 512, total_cpu: 2000, total_memory: 1024}]
```

### Scale a Nomad job

```elixir
scaled = ExHcl.walk(doc, fn
  %ExHcl.Attr{name: "count", expr: %ExHcl.Literal{value: n} = lit} = attr
  when is_integer(n) ->
    new_count = n * 2
    %{attr | expr: %{lit | value: new_count, raw: Integer.to_string(new_count)}}

  node -> node
end)

{:ok, text} = ExHcl.encode(scaled)
# Every group's count doubled.
```

## Packer: image builds

Packer templates define machine images:

```elixir
hcl = """
packer {
  required_plugins {
    amazon = {
      version = ">= 1.2.0"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

source "amazon-ebs" "base" {
  ami_name      = "my-app-{{timestamp}}"
  instance_type = "t3.micro"
  region        = "us-east-1"
  source_ami    = "ami-0c55b159cbfafe1f0"

  tags = {
    Name      = "my-app"
    BuildDate = "{{timestamp}}"
    Builder   = "packer"
  }
}

build {
  name    = "my-app"
  sources = ["source.amazon-ebs.base"]

  provisioner "shell" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y nginx"
    ]
  }

  provisioner "file" {
    source      = "config/nginx.conf"
    destination = "/etc/nginx/nginx.conf"
  }

  post-processor "manifest" {
    output = "manifest.json"
  }
}
"""

{:ok, doc} = ExHcl.parse(hcl)
```

### Extract build dependencies

```elixir
# What plugins does this build require?
{:ok, decoded} = ExHcl.decode(hcl)
plugins = decoded["packer"]["required_plugins"]

for {name, config} <- plugins do
  "#{name} #{config["version"]} from #{config["source"]}"
end

# What provisioners run in what order?
Enum.flat_map(doc, fn
  %ExHcl.Block{type: "build", body: build_body} ->
    build_body
    |> Enum.filter(&match?(%ExHcl.Block{type: "provisioner"}, &1))
    |> Enum.with_index()
    |> Enum.map(fn {%ExHcl.Block{labels: [type]}, idx} ->
      "Step #{idx + 1}: #{type}"
    end)

  _ -> []
end)
#=> ["Step 1: shell", "Step 2: file"]
```

## Boundary: access management

Boundary defines scopes, roles, and targets:

```elixir
hcl = """
resource "boundary_scope" "org" {
  scope_id                 = "global"
  name                     = "engineering"
  description              = "Engineering organization scope"
  auto_create_admin_role   = true
  auto_create_default_role = true
}

resource "boundary_scope" "project" {
  scope_id    = boundary_scope.org.id
  name        = "web-platform"
  description = "Web platform project"
}

resource "boundary_host_catalog_static" "web_servers" {
  scope_id = boundary_scope.project.id
  name     = "web-servers"
}

resource "boundary_host_static" "web_1" {
  host_catalog_id = boundary_host_catalog_static.web_servers.id
  name            = "web-1"
  address         = "10.0.1.10"
}

resource "boundary_host_static" "web_2" {
  host_catalog_id = boundary_host_catalog_static.web_servers.id
  name            = "web-2"
  address         = "10.0.1.11"
}

resource "boundary_target" "web_ssh" {
  scope_id     = boundary_scope.project.id
  name         = "web-ssh"
  type         = "tcp"
  default_port = 22

  host_source_ids = [boundary_host_set_static.web.id]
}

resource "boundary_role" "web_admin" {
  scope_id       = boundary_scope.project.id
  name           = "web-admin"
  grant_scope_id = boundary_scope.project.id
  grant_strings  = [
    "id=*;type=target;actions=authorize-session",
    "id=*;type=session;actions=read,read:self,cancel,cancel:self"
  ]
  principal_ids = ["u_1234567890"]
}
"""

{:ok, doc} = ExHcl.parse(hcl)
{:ok, decoded} = ExHcl.decode(hcl)
```

### Map the access hierarchy

```elixir
resources = decoded["resource"]

# Find all Boundary resource types and their relationships
for {type, instances} <- resources,
    String.starts_with?(type, "boundary_"),
    {name, attrs} <- instances do
  refs = attrs
    |> Enum.filter(fn {_k, v} -> is_struct(v, ExHcl.Unevaluated) end)
    |> Enum.map(fn {k, %ExHcl.Unevaluated{source: src}} -> "#{k} -> #{src}" end)

  %{
    type: String.replace(type, "boundary_", ""),
    name: name,
    references: refs
  }
end
```

## Cross-tool patterns

### Templatize any config

Every example above can be turned into a reusable template:

```elixir
{:ok, doc} = ExHcl.parse(any_hcl)
{template, variables} = ExHcl.to_template(doc)

# variables tells you exactly what needs to be filled in:
for {path, %{type: type, example: example}} <- variables do
  "#{Enum.join(path, ".")} (#{type}): #{inspect(example)}"
end
```

### Diff two configs structurally

```elixir
{:ok, old_map} = ExHcl.decode(old_hcl)
{:ok, new_map} = ExHcl.decode(new_hcl)

# Compare decoded maps — same structure, different values
diff = fn old, new, path ->
  for {k, v} <- new do
    old_v = Map.get(old, k)
    full_path = path ++ [k]
    cond do
      old_v == nil -> [{:added, full_path, v}]
      is_map(v) and is_map(old_v) -> diff.(old_v, v, full_path)
      v != old_v -> [{:changed, full_path, old_v, v}]
      true -> []
    end
  end
  |> List.flatten()
end

changes = diff.(old_map, new_map, [])
```

### Read HCL from JSON (Terraform Cloud API responses)

Terraform Cloud stores plans as HCL JSON. ExHcl parses both:

```elixir
# Same document, different syntax
{:ok, doc_from_hcl} = ExHcl.parse(native_hcl)
{:ok, doc_from_json} = ExHcl.parse(json_hcl, format: :json)

# Same API, same data model
{:ok, map1} = ExHcl.Decoder.decode(doc_from_hcl)
{:ok, map2} = ExHcl.Decoder.decode(doc_from_json)
```

### Generate configs programmatically

Build HCL documents from scratch using structs:

```elixir
alias ExHcl.{Document, Block, Attr, Literal}

doc = %Document{
  body: [
    %Block{
      type: "resource",
      labels: ["aws_instance", "generated"],
      body: [
        %Attr{name: "ami", expr: %Literal{value: "ami-abc123", raw: ~s("ami-abc123")}},
        %Attr{name: "instance_type", expr: %Literal{value: "t3.micro", raw: ~s("t3.micro")}},
        %Attr{name: "count", expr: %Literal{value: 1, raw: "1"}}
      ]
    }
  ]
}

{:ok, text} = ExHcl.encode(doc)
# resource "aws_instance" "generated" {
#   ami           = "ami-abc123"
#   instance_type = "t3.micro"
#   count         = 1
# }
```

## Summary

ExHcl gives you five operations on HCL data:

| Operation | Function | Returns |
|-----------|----------|---------|
| Parse | `ExHcl.parse/2` | Document tree (full fidelity) |
| Decode | `ExHcl.decode/2` | Plain maps (evaluated) |
| Navigate | `get_in/put_in` | Values or modified trees |
| Transform | `ExHcl.walk/2` | Modified document tree |
| Encode | `ExHcl.encode/1` | HCL text (round-trip safe) |

Plus templating (`to_template/1`, `fill_template/2`), JSON interop, and a
curated function registry for expression evaluation.

The document tree preserves everything. The decoded map evaluates everything.
Both use the same access patterns. Pick the layer that fits your use case —
or use both.
