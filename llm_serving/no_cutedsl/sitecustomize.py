"""Put on PYTHONPATH for DeepSeek-V4.1 on L40S (sm_89): vLLM's CuteDSL kernels for this model use bf16x2
instructions that exist only from sm_90. With has_cutedsl() False vLLM takes its own Triton kernels instead.
Changes nothing in the installed vLLM; Muse does not use this."""
import importlib.util, sys

NAME = 'vllm.utils.import_utils'


class Finder:
    @staticmethod
    def find_spec(name, path=None, target=None):
        if name != NAME:
            return None
        sys.meta_path.remove(Finder)
        spec = importlib.util.find_spec(name)
        run = spec.loader.exec_module

        def exec_module(module):
            run(module)
            module.has_cutedsl = lambda: False

        spec.loader.exec_module = exec_module
        return spec


sys.meta_path.insert(0, Finder)
