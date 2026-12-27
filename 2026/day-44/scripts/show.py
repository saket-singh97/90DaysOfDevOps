# prints every value in a YAML file with its type
# usage: python3 show.py file.yaml
import sys
import yaml


def show(value, path=""):
    if isinstance(value, dict):
        for key, child in value.items():
            show(child, f"{path}.{key}" if path else str(key))
    else:
        print(f"{path:32} {type(value).__name__:6} {value!r}")


with open(sys.argv[1]) as f:
    show(yaml.safe_load(f))
