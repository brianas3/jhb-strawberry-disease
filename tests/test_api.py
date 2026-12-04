from contextlib import ExitStack
from io import BytesIO
from types import SimpleNamespace
from unittest import TestCase
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
from PIL import Image

from src.api import app
from src.treatments import TREATMENT_FIELDS


class TreatmentApiTests(TestCase):
    def setUp(self):
        resources = ExitStack()
        self.addCleanup(resources.close)
        self.http = resources.enter_context(TestClient(app))
        self.database = MagicMock()
        mock_client = resources.enter_context(patch("src.treatments._client"))
        mock_client.return_value = self.database
        self.query = self.database.table.return_value.select.return_value.in_
        self.treatment = {
            "id": 25,
            "application_rate": None,
            "verification_status": "unverified",
            "local_registration_status": "not_verified",
            "product": {"name": "Mildew Cure"},
        }
        self.query.return_value.execute.return_value = SimpleNamespace(data=[
            {"code_number": 3, "model_label": "gray_mold", "symptoms": None,
             "treatments": [self.treatment]},
            {"code_number": 4, "model_label": "powdery_mildew", "treatments": []},
            {"code_number": 11, "model_label": "leaf_scorch", "treatments": []},
        ])
        self.predictions = [
            {"model_label": "leaf_scorch", "probability": 0.002},
            {"model_label": "gray_mold", "probability": 0.99},
            {"model_label": "powdery_mildew", "probability": 0.007},
        ]

    def check_treatment_response(self, response):
        self.assertEqual(response.status_code, 200, response.text)
        body = response.json()
        labels = ["gray_mold", "powdery_mildew", "leaf_scorch"]
        self.assertEqual(body["treatment_use"], "reference_only")
        self.assertEqual([row["model_label"] for row in body["predictions"]], labels)
        self.assertEqual([row["probability"] for row in body["predictions"]], [0.99, 0.007, 0.002])
        first = body["predictions"][0]
        self.assertIsNone(first["disease"]["symptoms"])
        self.assertEqual(first["treatments"], [self.treatment])
        self.database.table.assert_called_once_with("diseases")
        self.database.table.return_value.select.assert_called_once_with(TREATMENT_FIELDS)
        self.query.assert_called_once_with("model_label", labels)
        self.query.return_value.execute.assert_called_once_with()
        return body

    def test_predict_marks_high_probability_as_not_evaluated(self):
        with Image.new("RGB", (32, 32)) as image, BytesIO() as buffer:
            image.save(buffer, format="PNG")
            photo = buffer.getvalue()
        with patch("src.api.predict_top_three", return_value=self.predictions):
            response = self.http.post("/api/predict", files={"file": ("sample.png", photo, "image/png")})

        body = self.check_treatment_response(response)
        self.assertEqual(body["image_suitability_status"], "not_evaluated")
        self.assertEqual(body["prediction_use"], "research_only")

    def test_treatment_multi_keeps_existing_response_and_queries_top_three(self):
        predictions = [*self.predictions, {"model_label": "common_leaf_spot", "probability": 0.001}]
        response = self.http.post("/api/treatment/multi", json={"predictions": predictions})

        body = self.check_treatment_response(response)
        self.assertEqual(set(body), {"predictions", "treatment_use"})
