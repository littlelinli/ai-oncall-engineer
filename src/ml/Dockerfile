
# Lambda kezekshi-ml: ONNX strategies
FROM public.ecr.aws/lambda/python:3.12

COPY requirements.txt ${LAMBDA_TASK_ROOT}/
RUN pip install --no-cache-dir -r ${LAMBDA_TASK_ROOT}/requirements.txt

COPY handler.py ${LAMBDA_TASK_ROOT}/
COPY common.py ${LAMBDA_TASK_ROOT}/
COPY strategies/ ${LAMBDA_TASK_ROOT}/strategies/
COPY models/ ${LAMBDA_TASK_ROOT}/models/

CMD ["handler.handler"]
