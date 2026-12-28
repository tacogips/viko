"""Compatibility entry point for the transport verification."""
import os
import sys

if __name__ == "__main__":
    os.execvp("raven", ["raven", "verify", "specs/transport.qnt", *sys.argv[1:]])
