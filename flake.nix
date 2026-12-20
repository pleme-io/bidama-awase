{
  description = "bidama-awase, a blue distribution - awase: modal key bindings ranked and layered the settei way";

  inputs.blue.url = "github:pleme-io/blue";

  outputs = { blue, ... }: blue.lib.project { src = ./.; };
}
