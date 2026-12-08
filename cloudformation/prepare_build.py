import json
import os
from pathlib import Path
from shutil import copyfile


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def main():
    source = Path(__file__).resolve().parent
    test_dir = source / "build" / "taskcat"
    deploy_dir = source / "build" / "deploy"
    region = os.environ["AWS_REGION"]
    zone = os.environ["NETWORK_AVAILABILITY_ZONE"]
    if not zone.startswith(region):
        raise ValueError(f"Availability Zone {zone!r} must belong to Region {region!r}.")

    with (source / "network.parameters.json").open(encoding="utf-8") as stream:
        parameters = json.load(stream)
    if not isinstance(parameters, dict) or not all(
        isinstance(value, str) for value in parameters.values()
    ):
        raise ValueError("network.parameters.json must map parameter names to strings.")

    parameters.update(
        AvailabilityZone=zone,
        InstanceProfileName=os.environ["NETWORK_INSTANCE_PROFILE"],
    )

    for directory in (test_dir, deploy_dir):
        directory.mkdir(parents=True, exist_ok=True)
        copyfile(source / "network.yaml", directory / "network.yaml")

    write_json(deploy_dir / "network.parameters.json", {"Parameters": parameters})
    test_parameters = {**parameters, "NamePrefix": "nt548-lab02-cfn-test"}
    write_json(
        test_dir / ".taskcat.yml",
        {
            "project": {
                "name": "nt548-lab02-cfn",
                "regions": [region],
                "s3_bucket": os.environ["TASKCAT_BUCKET"],
            },
            "tests": {
                "network": {
                    "template": "network.yaml",
                    "role_name": os.environ["TASKCAT_STACK_ROLE_NAME"],
                    "parameters": test_parameters,
                }
            },
        },
    )


if __name__ == "__main__":
    main()
